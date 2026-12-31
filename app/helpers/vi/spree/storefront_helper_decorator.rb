module Vi
  module Spree
    module StorefrontHelperDecorator
      NO_FLAG_CODES = %w[ru].freeze

      def svg_country_icon(country_code)
        return super unless NO_FLAG_CODES.include?(country_code.to_s.downcase)

        tag.span('404', class: 'locale-no-flag')
      end
    end
  end
end

unless Spree::StorefrontHelper.included_modules.include?(Vi::Spree::StorefrontHelperDecorator)
  Spree::StorefrontHelper.prepend Vi::Spree::StorefrontHelperDecorator
end
