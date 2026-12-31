# frozen_string_literal: true

require 'json'

class ScraperRecipeImporter
  Result = Struct.new(:created, :updated, :skipped, :errors, keyword_init: true) do
    def total = created + updated + skipped
    def summary = "created: #{created}, updated: #{updated}, unchanged: #{skipped}, errors: #{errors.size}"
  end

  LOCALE_FILES = { 'uk' => 'recipe.json', 'en' => 'recipe-en.json', 'ru' => 'recipe-ru.json', 'es' => 'recipe-es.json' }.freeze
  DEFAULT_ROOT = '../scraper/data'
  SOURCE_URL_KEY = 'source_url'

  TAXONOMIES = { 'categories' => 'Categories', 'topics' => 'Topics' }.freeze
  TAXONOMY_TRANSLATIONS = {
    'Categories' => { 'en' => 'Categories', 'uk' => 'Категорії', 'ru' => 'Категории', 'es' => 'Categorías' },
    'Topics' => { 'en' => 'Topics', 'uk' => 'Теми', 'ru' => 'Темы', 'es' => 'Temas' }
  }.freeze
  MAIN_IMAGE_ALT = 'main'
  MAIN_IMAGE_ALT_AT = ->(position) { position <= 1 ? MAIN_IMAGE_ALT : "#{MAIN_IMAGE_ALT}:#{position}" }
  STEP_IMAGE_POSITION_OFFSET = 100

  def initialize(root = nil, store: nil, limit: nil, categories: nil, attach_images: true, status: nil)
    @root = Pathname.new(File.expand_path(root.presence || ENV.fetch('RECIPES_PATH', DEFAULT_ROOT), Rails.root))
    @store = store || Spree::Store.default
    @limit = limit&.to_i
    @categories = Array(categories).map(&:to_s).presence
    @attach_images = attach_images
    @status = status.presence || 'active'
    raise ArgumentError, "Unknown status: #{@status}" unless Spree::Product::STATUSES.include?(@status)
  end

  def self.call(...) = new(...).call

  def call
    raise ArgumentError, "Recipes folder not found: #{@root}" unless @root.directory?

    result = Result.new(created: 0, updated: 0, skipped: 0, errors: [])

    recipe_dirs.each do |dir|
      I18n.with_locale(I18n.default_locale) { upsert(dir, result) }
    rescue StandardError => e
      result.errors << "#{dir.basename}: #{e.class}: #{e.message}"
    end

    result
  end

  def recipe_dirs
    dirs = @root.glob('*/*/recipe.json').sort.map(&:dirname)
    dirs = dirs.select { |dir| @categories.any? { |category| dir.parent.basename.to_s.include?(category) } } if @categories
    @limit ? dirs.first(@limit) : dirs
  end

  private

  def upsert(dir, result)
    documents = read_documents(dir)
    base = documents[default_locale] || documents['uk'] || documents.values.first
    raise 'no readable recipe.json' if base.nil?

    product = find_or_initialize(base)
    created = product.new_record?

    changed = assign_product(product, documents, base)
    changed = true if product.changed? || product.new_record?
    product.save! if changed

    changed |= assign_recipes(product, documents)

    changed |= assign_taxons(product, documents)
    changed |= attach_images(product, dir, base) if @attach_images

    if created
      result.created += 1
    elsif changed
      result.updated += 1
    else
      result.skipped += 1
    end
  end

  def read_documents(dir)
    LOCALE_FILES.each_with_object({}) do |(locale, file), memo|
      path = dir.join(file)
      next unless path.file?

      memo[locale] = JSON.parse(path.read)
    rescue JSON::ParserError
      next
    end
  end

  def find_or_initialize(base)
    url = base['url'].to_s
    existing = Spree::Product.where("public_metadata ->> :key = :url", key: SOURCE_URL_KEY, url: url).first if url.present?
    existing || Spree::Product.new
  end

  def assign_product(product, documents, base)
    before = [product.public_metadata, translations_snapshot(product)]

    documents.each do |locale, document|
      title = Recipes::Payload.presence(document['title']) || Recipes::Payload.presence(document['seo_title'])
      description = Recipes::Payload.presence(document['seo_description'])
      Mobility.with_locale(locale) do
        product.name = title if title.present?
        product.description = description if description.present?
        product.meta_title = Recipes::Payload.presence(document['seo_title']) || title
        product.meta_description = Recipes::Payload.presence(document['seo_description'])
      end
    end

    default_document = documents[default_locale] || documents.values.first
    product.meta_keywords = Recipes::Payload.presence(default_document['keywords'])

    product.public_metadata = (product.public_metadata || {}).merge(SOURCE_URL_KEY => base['url'])
    product.store = @store if product.store_id.nil?
    product.status = @status if product.new_record?
    product.tag_list = Array(base['tags']).map { |tag| tag.to_s.delete_prefix('#').strip }.reject(&:blank?) if product.respond_to?(:tag_list=)

    before != [product.public_metadata, translations_snapshot(product)]
  end

  def assign_recipes(product, documents)
    before = product.recipes
    product.recipes = documents.transform_values { |document| Recipes::Payload.from_scraper(document) }
    before != product.reload.recipes
  end

  def translations_snapshot(product)
    LOCALE_FILES.keys.map { |locale| Mobility.with_locale(locale) { [product.name, product.description] } }
  end

  def assign_taxons(product, documents)
    changed = false

    TAXONOMIES.each do |key, taxonomy_name|
      names_by_locale = documents.transform_values do |document|
        Array(document[key]).map { |name| name.to_s.strip }.reject(&:blank?)
      end
      base_names = names_by_locale[default_locale].presence || names_by_locale.values.find(&:present?)
      next if base_names.blank?

      taxonomy = find_or_create_taxonomy(taxonomy_name)
      taxons = base_names.each_with_index.map do |name, index|
        find_or_create_taxon(taxonomy, name, translations_at(names_by_locale, index, base_names.size))
      end

      missing = taxons - product.taxons
      next if missing.empty?

      product.taxons << missing
      changed = true
    end

    changed
  end

  def translations_at(names_by_locale, index, expected_size)
    names_by_locale.each_with_object({}) do |(locale, names), memo|
      next unless names.size == expected_size

      memo[locale] = names[index] if names[index].present?
    end
  end

  def find_or_create_taxonomy(name)
    @taxonomies ||= {}
    @taxonomies[name] ||= begin
      taxonomy = Mobility.with_locale(default_locale) { Spree::Taxonomy.find_by(name: name, store: @store) }
      taxonomy ||= Mobility.with_locale(default_locale) { Spree::Taxonomy.create!(name: name, store: @store) }
      apply_translations(taxonomy, TAXONOMY_TRANSLATIONS.fetch(name, {}))
      taxonomy
    end
  end

  def find_or_create_taxon(taxonomy, name, translations)
    root = taxonomy.root
    taxon = Mobility.with_locale(default_locale) do
      Spree::Taxon.where(parent_id: root.id).where('LOWER(spree_taxons.name) = ?', name.downcase).first
    end
    taxon ||= Mobility.with_locale(default_locale) { Spree::Taxon.create!(name: name, taxonomy: taxonomy, parent_id: root.id) }
    apply_translations(taxon, translations)
    taxon
  end

  def apply_translations(record, names)
    names.each do |locale, value|
      Mobility.with_locale(locale) { record.name = value if record.name != value }
    end
    record.save! if record.changed?
  end

  def attach_images(product, dir, base)
    changed = false
    main_position = 0

    Array(base['images']).each do |image|
      step = image['role'].to_s == 'step'
      main_position += 1 unless step

      path = dir.join(image['file'].to_s)
      next unless path.file?

      alt, position = if step
                        [Recipes::Payload::STEP_IMAGE_ALT.call(image['step']), STEP_IMAGE_POSITION_OFFSET + image['step'].to_i]
                      else
                        [MAIN_IMAGE_ALT_AT.call(main_position), main_position]
                      end
      next if product.media.any? { |asset| asset.alt == alt }

      asset = product.media.new(alt: alt, position: position)
      asset.attachment.attach(io: path.open, filename: path.basename.to_s)
      asset.save!
      changed = true
    end

    product.reload.update_thumbnail! if changed && product.respond_to?(:update_thumbnail!)
    changed
  end

  def default_locale
    I18n.default_locale.to_s
  end
end
