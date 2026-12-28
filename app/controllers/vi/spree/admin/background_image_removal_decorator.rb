module Vi
  module Spree
    module Admin
      module BackgroundImageRemovalDecorator
        def self.prepended(base)
          callbacks = base.update.after_methods
          base.update.after(:remove_background_image_asset) unless callbacks.include?(:remove_background_image_asset)
        end

        private

        def remove_background_image_asset
          remove_assets(%w[background_image])
        end
      end
    end
  end
end

[Spree::Admin::ProductsController, Spree::Admin::TaxonsController].each do |controller|
  next if controller.included_modules.include?(Vi::Spree::Admin::BackgroundImageRemovalDecorator)

  controller.prepend Vi::Spree::Admin::BackgroundImageRemovalDecorator
end
