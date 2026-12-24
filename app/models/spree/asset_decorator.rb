module Vi
  module Spree
    module AssetVariantSizes
      module_function

      def apply!
        reflection = ::Spree::Asset.attachment_reflections['attachment']
        return log('no attachment reflection') if reflection.nil?
        return log('reflection has no named_variants') unless reflection.respond_to?(:named_variants)

        sizes = ::Spree::Config.product_image_variant_sizes
        return log('no configured variant sizes') if sizes.blank?

        log("config says #{sizes.inspect}")
        changed = []

        reflection.named_variants.each do |name, named_variant|
          size = sizes[name.to_sym]
          next if size.blank?
          next unless named_variant.respond_to?(:transformations)

          transformations = named_variant.transformations
          next unless transformations.is_a?(Hash) && transformations.key?(:resize_to_fill)
          next if transformations[:resize_to_fill] == size

          changed << [name, transformations[:resize_to_fill].dup, size]
          transformations[:resize_to_fill] = size
        end

        changed.each do |name, from, to|
          log("variant #{name}: resize_to_fill #{from.inspect} -> #{to.inspect}")
        end

        changed.size
      rescue StandardError => e
        log("could not apply variant sizes: #{e.class}: #{e.message}")
        0
      end

      def log(message)
        Rails.logger.info("[vi] asset variant sizes: #{message}")
        0
      end
    end
  end
end

Vi::Spree::AssetVariantSizes.apply!
Rails.application.config.after_initialize { Vi::Spree::AssetVariantSizes.apply! }
