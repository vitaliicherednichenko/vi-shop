module Vi
  module Spree
    module TaxonDecorator
      def self.prepended(base)
        base.has_one_attached :background_image, service: ::Spree.public_storage_service_name
      end
    end
  end
end
Spree::Taxon.prepend Vi::Spree::TaxonDecorator if Spree::Taxon.included_modules.exclude?(Vi::Spree::TaxonDecorator)
