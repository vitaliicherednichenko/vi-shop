module Spree
  module PageSections
    module NewsletterDecorator
      def self.prepended(base)
        base.preference :image_url, :string
      end

      def available_blocks_to_add
        super + [Spree::PageBlocks::SocialLinks]
      end
    end
  end
end

Spree::PageSections::Newsletter.prepend(Spree::PageSections::NewsletterDecorator)
