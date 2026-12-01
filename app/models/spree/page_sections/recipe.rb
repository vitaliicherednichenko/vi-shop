# frozen_string_literal: true

module Spree
  module PageSections
    class Recipe < Spree::PageSection
      TOP_PADDING_DEFAULT = 40
      BOTTOM_PADDING_DEFAULT = 64
      TOP_BORDER_WIDTH_DEFAULT = 0

      preference :heading, :string, default: ''
      preference :heading_size, :string, default: 'large'
      preference :heading_alignment, :string, default: 'left'

      preference :show_intro, :boolean, default: true
      preference :show_meta, :boolean, default: true
      preference :show_ingredients, :boolean, default: true
      preference :show_steps, :boolean, default: true
      preference :show_tips, :boolean, default: true
      preference :show_nutrition, :boolean, default: true
      preference :show_topics, :boolean, default: true
      preference :show_tags, :boolean, default: true

      def icon_name
        'chef-hat'
      end
    end
  end
end
