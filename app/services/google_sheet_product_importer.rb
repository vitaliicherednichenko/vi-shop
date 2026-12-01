# frozen_string_literal: true

require "csv"
require "faraday"
require "faraday/follow_redirects"

class GoogleSheetProductImporter
  Result = Struct.new(:created, :updated, :skipped, :errors, keyword_init: true) do
    def total = created + updated + skipped
    def summary
      Spree.t(
        'admin.product_import.summary',
        created: created, updated: updated, skipped: skipped, errors: errors.size
      )
    end
  end

  class InvalidUrlError < StandardError; end

  PROPERTY_HEADER = /\Aproperty\s*[:\-_]\s*(.+)\z/i
  DEFAULT_TAXONOMY = "Categories"
  TAXON_KEYS = %i[taxons taxonomies category].freeze
  IMAGE_KEYS = %i[image_urls image_url].freeze
  TRANSLATED_FIELDS = %w[name description].freeze
  TRANSLATION_HEADER = /\A(#{TRANSLATED_FIELDS.join('|')}):([a-z]{2}(?:-[a-z]{2})?)\z/i
  RECIPE_HEADER = /\A(#{Recipes::CSVFormat::KEYS.join('|')})(?::([a-z]{2}(?:-[a-z]{2})?))?\z/i

  def initialize(sheet_url, store: nil)
    @sheet_url = sheet_url.to_s.strip
    @store = store || Spree::Store.default
  end

  def self.call(...) = new(...).call

  def call
    result = Result.new(created: 0, updated: 0, skipped: 0, errors: [])
    csv = CSV.parse(fetch_csv, headers: true)

    csv.each_with_index do |row, index|
      attrs = normalize_row(row)
      name = attrs[:name].to_s.strip

      if name.blank?
        result.skipped += 1
        next
      end

      begin
        I18n.with_locale(I18n.default_locale) do
          upsert_product(attrs, row, name, result)
        end
      rescue => e
        result.errors << Spree.t('admin.product_import.row_error', row: index + 2, name: name, message: e.message)
      end
    end

    result
  end

  def csv_export_url
    id = @sheet_url[%r{/spreadsheets/d/([A-Za-z0-9_-]+)}, 1]
    raise InvalidUrlError, Spree.t('admin.product_import.errors.invalid_url') if id.blank?

    gid = @sheet_url[/[#&?]gid=(\d+)/, 1]
    url = "https://docs.google.com/spreadsheets/d/#{id}/export?format=csv"
    url += "&gid=#{gid}" if gid.present?
    url
  end

  private

  def fetch_csv
    response = connection.get(csv_export_url)
    unless response.success?
      raise InvalidUrlError, Spree.t('admin.product_import.errors.download_failed', status: response.status)
    end

    body = response.body.to_s
    if body.lstrip.start_with?("<")
      raise InvalidUrlError, Spree.t('admin.product_import.errors.not_public')
    end

    body.force_encoding("UTF-8")
  end

  def connection
    @connection ||= Faraday.new do |f|
      f.response :follow_redirects
      f.adapter Faraday.default_adapter
    end
  end

  def normalize_row(row)
    row.to_h.transform_keys { |k| k.to_s.strip.downcase.tr(" ", "_").to_sym }
  end

  def upsert_product(attrs, row, name, result)
    product = find_existing(attrs, name)
    new_record = product.nil?
    product ||= Spree::Product.new(name: name)

    apply_attributes(product, attrs)
    translations_changed = apply_translations(product, attrs)
    attributes_changed = product.changed? || master_changed?(product) || translations_changed
    store_changed = product.store_id != @store.id
    product.store = @store if store_changed
    product.save!

    recipes_changed = apply_recipes(product, attrs)

    properties_changed = apply_properties(product, row, attrs)
    taxons_changed = apply_taxons(product, attrs)
    topics_changed = apply_topics(product, attrs)
    image_changed = sync_image(product, attrs)

    if new_record
      result.created += 1
    elsif attributes_changed || store_changed || properties_changed || taxons_changed || topics_changed || image_changed || recipes_changed
      result.updated += 1
    end
  end

  def master_changed?(product)
    master = product.master
    return false if master.nil?

    master.new_record? || master.changed? ||
      (master.default_price && (master.default_price.new_record? || master.default_price.changed?))
  end

  def find_existing(attrs, name)
    sku = attrs[:sku].to_s.strip
    if sku.present?
      variant = Spree::Variant.find_by(sku: sku)
      return variant.product if variant
    end
    Spree::Product.find_by(name: name)
  end

  def apply_attributes(product, attrs)
    product.name = attrs[:name].to_s.strip if attrs[:name].present?
    product.description = attrs[:description] if attrs.key?(:description)
    product.sku = attrs[:sku].to_s.strip if attrs[:sku].present?
    product.price = parse_price(attrs[:price]) if attrs[:price].present?

    if product.respond_to?(:image_urls=) && (image_key = IMAGE_KEYS.find { |k| attrs.key?(k) })
      product.image_urls = attrs[:image_urls].presence || attrs[image_key]
    end
    if product.respond_to?(:video_url=) && attrs.key?(:video_url)
      product.video_url = attrs[:video_url].to_s.strip.presence
    end

    if attrs[:card_size].present? && product.respond_to?(:card_size=)
      product.card_size = attrs[:card_size].to_s.strip.downcase
    end

    product.tag_list = split_list(attrs[:tags]) if attrs.key?(:tags) && product.respond_to?(:tag_list=)
  end

  def apply_recipes(product, attrs)
    return false unless product.respond_to?(:recipes=)

    cells_by_locale = Hash.new { |hash, key| hash[key] = {} }
    attrs.each do |key, value|
      match = RECIPE_HEADER.match(key.to_s)
      next if match.nil?

      locale = (match[2].presence || I18n.default_locale).to_s.downcase
      cells_by_locale[locale][match[1].downcase.to_sym] = value
    end
    return false if cells_by_locale.empty?

    before = product.recipes
    product.recipes = cells_by_locale.transform_values { |cells| Recipes::CSVFormat.parse(cells) }
    before != product.reload.recipes
  end

  def parse_price(value)
    value.to_s.gsub(/[^\d.,]/, "").tr(",", ".").to_f
  end

  def apply_translations(product, attrs)
    changed = false
    attrs.each do |key, value|
      match = key.to_s.match(TRANSLATION_HEADER)
      next unless match

      changed = true if set_translation(product, match[1].downcase, match[2].downcase.to_sym, value)
    end
    changed
  end

  def set_translation(product, field, locale, value)
    value = value.to_s.strip
    Mobility.with_locale(locale) do
      return false if product.public_send(field).to_s == value

      product.public_send("#{field}=", value.presence)
    end
    true
  end

  def apply_properties(product, row, attrs)
    changed = false

    row.headers.each do |header|
      match = header.to_s.strip.match(PROPERTY_HEADER)
      next unless match

      name = match[1].strip
      value = row[header].to_s.strip

      changed = true if value.blank? ? remove_property(product, name) : set_property(product, name, value)
    end

    attrs[:properties].to_s.split(/[;\n]+/).each do |pair|
      key, value = pair.split(":", 2).map { |part| part.to_s.strip }
      changed = true if key.present? && value.present? && set_property(product, key, value)
    end

    changed
  end

  def set_property(product, presentation, value)
    return false if product.property(presentation.parameterize) == value

    product.set_property(presentation, value, presentation)
    true
  end

  def remove_property(product, presentation)
    product_property = product.product_properties
                              .joins(:property)
                              .find_by(spree_properties: { name: presentation.parameterize })
    return false if product_property.nil?

    product_property.destroy
    true
  end

  TOPICS_TAXONOMY = "Topics"
  TOPICS_HEADER = /\Atopics(?::([a-z]{2}(?:-[a-z]{2})?))?\z/i

  def split_list(value)
    value.to_s.split(/[;,\n]+/).map(&:strip).reject(&:blank?)
  end

  def apply_topics(product, attrs)
    by_locale = {}
    attrs.each do |key, value|
      match = TOPICS_HEADER.match(key.to_s)
      next if match.nil?

      by_locale[(match[1].presence || I18n.default_locale).to_s.downcase] = split_list(value)
    end
    return false if by_locale.empty?

    base_names = by_locale[I18n.default_locale.to_s].presence || by_locale.values.find(&:present?)
    return false if base_names.blank?

    taxonomy = Spree::Taxonomy.find_or_create_by!(name: TOPICS_TAXONOMY, store: @store)
    taxons = base_names.each_with_index.map do |name, index|
      translations = by_locale.each_with_object({}) do |(locale, names), memo|
        memo[locale] = names[index] if names.size == base_names.size && names[index].present?
      end
      find_or_create_topic_taxon(taxonomy, name, translations)
    end

    missing = taxons - product.taxons
    return false if missing.empty?

    product.taxons << missing
    true
  end

  def find_or_create_topic_taxon(taxonomy, name, translations)
    root = taxonomy.root
    taxon = Mobility.with_locale(I18n.default_locale) do
      Spree::Taxon.where(parent_id: root.id).where('LOWER(spree_taxons.name) = ?', name.downcase).first
    end
    taxon ||= Mobility.with_locale(I18n.default_locale) { Spree::Taxon.create!(name: name, taxonomy: taxonomy, parent_id: root.id) }
    translations.each do |locale, value|
      Mobility.with_locale(locale) { taxon.name = value if taxon.name != value }
    end
    taxon.save! if taxon.changed?
    taxon
  end

  def apply_taxons(product, attrs)
    present_keys = TAXON_KEYS.select { |key| attrs.key?(key) }
    return false if present_keys.empty?

    desired = present_keys.filter_map { |key| attrs[key] }.join(";")
                          .split(/[;\n]+/).map(&:strip).reject(&:blank?)
                          .filter_map { |path| find_or_create_taxon_path(path) }
                          .uniq

    sync_taxons(product, desired)
  end

  def sync_taxons(product, desired)
    current = product.taxons.to_a
    changed = false

    (desired - current).each do |taxon|
      product.taxons << taxon
      changed = true
    end

    (current - desired).each do |taxon|
      product.taxons.delete(taxon)
      changed = true
    end

    changed
  end

  def find_or_create_taxon_path(path)
    segments = path.split(/>|→|\//).map(&:strip).reject(&:blank?)
    return if segments.empty?

    taxonomy_name = segments.size > 1 ? segments.shift : DEFAULT_TAXONOMY
    taxonomy = Spree::Taxonomy.find_or_create_by!(name: taxonomy_name, store: @store)

    parent = taxonomy.root
    segments.each do |segment|
      parent = taxonomy.taxons.find_or_create_by!(name: segment, parent_id: parent.id)
    end
    parent
  end

  def sync_image(product, attrs)
    return false unless IMAGE_KEYS.any? { |key| attrs.key?(key) }

    url = product.respond_to?(:public_image_url) ? product.public_image_url : attrs[:image_url]

    if url.blank?
      return false if product.media.empty?

      product.media.destroy_all
      return true
    end

    return false if product.media.any?

    response = connection.get(url)
    return false unless response.success?

    filename = File.basename(URI.parse(url).path).presence || "image.jpg"
    image = product.media.new
    image.attachment.attach(io: StringIO.new(response.body), filename: filename)
    image.save
    true
  rescue => e
    Rails.logger.warn("[GoogleSheetProductImporter] image sync failed for #{product.name}: #{e.message}")
    false
  end
end
