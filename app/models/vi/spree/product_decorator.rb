module Vi
  module Spree
    module ProductDecorator
      def self.prepended(base)
        base.has_one_attached :background_image, service: ::Spree.public_storage_service_name

        base.before_validation :generate_sku, on: :create
        base.before_validation :set_default_price, on: :create
        base.after_create :set_default_shop_stock
        base.after_create_commit :notify_new_product_on_telegram

        base.scope :ascend_by_translated_name, -> { ProductDecorator.order_by_translated_name(self, :asc) }
        base.scope :descend_by_translated_name, -> { ProductDecorator.order_by_translated_name(self, :desc) }
      end

      def self.order_by_translated_name(relation, direction)
        products = ::Spree::Product.quoted_table_name
        translations = ::Spree::Product::Translation.quoted_table_name
        locale = relation.connection.quote(Mobility.locale.to_s)
        sort_name = Arel.sql("COALESCE(vi_name_sort.name, #{products}.name)")

        relation.
          joins("LEFT OUTER JOIN #{translations} vi_name_sort ON vi_name_sort.spree_product_id = #{products}.id AND vi_name_sort.locale = #{locale}").
          select("#{products}.*").
          select(Arel::Nodes::As.new(sort_name, Arel.sql('vi_sort_name'))).
          order(direction == :desc ? sort_name.desc : sort_name.asc)
      end

      def set_default_price
        return if master.prices.any? { |p| p.price_list_id.nil? && p.amount.present? }

        self.price = 1
      end

      def notify_new_product_on_telegram
        TelegramNotificationJob.perform_later("🆕 Нове оголошення: #{name}")
      end

      def set_default_shop_stock
        location = ::Spree::StockLocation.find_by(default: true) || ::Spree::StockLocation.first
        return unless location

        stock_item = location.stock_item_or_create(master)
        stock_item.set_count_on_hand(1) if stock_item.count_on_hand.to_i.zero?
      end

      def generate_sku
        return if sku.present?

        prefix = name.to_s.parameterize(separator: '').upcase[0, 8].presence || 'SKU'

        self.sku = Enumerator
                   .produce { "#{prefix}-#{SecureRandom.alphanumeric(5).upcase}" }
                   .find { |candidate| ::Spree::Variant.where(sku: candidate).none? }
      end

      CARD_SIZES = %w[normal wide large].freeze unless const_defined?(:CARD_SIZES, false)

      def card_size
        size = public_metadata&.dig('card_size').to_s
        CARD_SIZES.include?(size) ? size : 'normal'
      end

      def card_size=(value)
        self.public_metadata = (public_metadata || {}).merge('card_size' => value.to_s)
      end

      RECIPE_NAMESPACE = 'recipe' unless const_defined?(:RECIPE_NAMESPACE, false)
      RECIPE_LOCALES = %w[en uk ru es].freeze unless const_defined?(:RECIPE_LOCALES, false)

      def recipe(locale = I18n.locale)
        stored = recipes
        return if stored.blank?

        stored[locale.to_s].presence ||
          stored[I18n.default_locale.to_s].presence ||
          stored.values.find(&:present?)
      end

      def recipe?(locale = I18n.locale)
        recipe(locale).present?
      end

      def recipes
        metafields.select { |metafield| metafield.metafield_definition&.namespace == RECIPE_NAMESPACE }.
          each_with_object({}) do |metafield, memo|
            body = metafield.serialize_value
            memo[metafield.metafield_definition.key] = body if body.is_a?(Hash) && body.present?
          end
      end

      def recipes=(payloads)
        payloads.to_h.each do |locale, body|
          locale = locale.to_s
          next if locale.blank?

          ProductDecorator.ensure_recipe_metafield_definition!(locale)
          set_metafield("#{RECIPE_NAMESPACE}.#{locale}", body.presence)
        end
      end

      def self.ensure_recipe_metafield_definition!(locale)
        ::Spree::MetafieldDefinition.find_or_create_by!(
          namespace: RECIPE_NAMESPACE, key: locale.to_s, resource_type: 'Spree::Product'
        ) do |definition|
          definition.metafield_type = 'Spree::Metafields::Json'
          definition.name = "Recipe (#{locale})"
          definition.display_on = 'both'
        end
      end

      def page_background_image
        return background_image if background_image.attached?

        background_image_taxon&.background_image
      end

      def background_image_taxon
        taxons.
          includes(background_image_attachment: :blob).
          select { |taxon| taxon.background_image.attached? }.
          max_by { |taxon| taxon.depth.to_i }
      end

      def video_url
        public_metadata&.dig('video_url')
      end

      def video_url=(url)
        self.public_metadata = (public_metadata || {}).merge('video_url' => url.presence)
      end

      def public_image_urls
        raw = public_metadata && (public_metadata[:image_urls] || public_metadata[:image_url])
        Array(raw).map { |u| u.to_s.strip }.reject(&:blank?)
      end

      def public_image_url
        public_image_urls.first
      end

      def image_urls
        public_image_urls.join("\n")
      end

      def image_urls=(value)
        urls = value.is_a?(Array) ? value : value.to_s.split(/[\r\n,]+/)
        urls = urls.map(&:strip).reject(&:blank?)
        self.public_metadata = (public_metadata || {}).merge('image_urls' => urls)
      end
    end
  end
end
Spree::Product.prepend Vi::Spree::ProductDecorator if Spree::Product.included_modules.exclude?(Vi::Spree::ProductDecorator)
