module Vi
  module Spree
    # Spree 5.4.6 renders a page block without a link as `block&.call&.html_safe`
    # (spree_storefront page_helper.rb). In an ERB template the block writes straight
    # into the output buffer *and* returns it, so `<%= page_builder_link_to(...) do %>`
    # appends that markup a second time: the slide ends up with extra closing tags and
    # the browser re-parents the following slides outside `.swiper-wrapper`, leaving the
    # carousel stuck on one slide. `capture` runs the block without touching the buffer.
    module PageHelperDecorator
      def page_builder_link_to(link, options = {}, &block)
        return super if link.present?

        block ? capture(&block) : options[:label]
      end
    end
  end
end
Spree::PageHelper.prepend Vi::Spree::PageHelperDecorator if Spree::PageHelper.included_modules.exclude?(Vi::Spree::PageHelperDecorator)
