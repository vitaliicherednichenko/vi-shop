# Page builder content is translated on the storefront only — see
# Spree::PageContentTranslations::Current for why it is off everywhere else.
module Spree
  module StoreControllerDecorator
    def self.prepended(base)
      base.prepend_before_action :enable_page_content_translations
    end

    private

    def enable_page_content_translations
      Spree::PageContentTranslations::Current.enabled = true
    end
  end
end

Spree::StoreController.prepend(Spree::StoreControllerDecorator)
