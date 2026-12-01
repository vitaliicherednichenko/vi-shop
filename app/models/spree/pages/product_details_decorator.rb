module Spree
  module Pages
    module ProductDetailsDecorator
      def default_sections
        sections = super
        recipe = Spree::PageSections::Recipe.new

        index = sections.index { |section| section.is_a?(Spree::PageSections::RelatedProducts) }
        index ? sections.insert(index, recipe) : sections + [recipe]
      end
    end
  end
end

Spree::Pages::ProductDetails.prepend(Spree::Pages::ProductDetailsDecorator)
