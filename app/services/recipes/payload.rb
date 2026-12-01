# frozen_string_literal: true

module Recipes
  module Payload
    KEYS = %w[
      intro servings cooking_time difficulty ingredient_groups steps sections
      nutrition rating cuisine source_url
      seo_title seo_description seo_keywords
    ].freeze

    STEP_IMAGE_ALT = ->(number) { "step:#{number}" }

    module_function

    def from_scraper(json)
      compact(
        'intro' => text_list(json['intro']),
        'servings' => presence(json['servings']),
        'cooking_time' => presence(json['cooking_time']),
        'difficulty' => presence(json['difficulty']),
        'ingredient_groups' => ingredient_groups(json['ingredient_groups']),
        'steps' => steps(json['steps']),
        'sections' => sections(json['sections']),
        'nutrition' => nutrition(json['nutrition']),
        'rating' => presence(json['rating']),
        'cuisine' => text_list(json['cuisine']),
        'source_url' => presence(json['url']),
        'seo_title' => presence(json['seo_title']),
        'seo_description' => presence(json['seo_description']),
        'seo_keywords' => presence(json['keywords'])
      )
    end

    def ingredient_groups(groups)
      Array(groups).filter_map do |group|
        items = text_list(group['items'])
        next if items.empty?

        compact('group' => presence(group['group']), 'items' => items)
      end
    end

    def steps(steps)
      Array(steps).each_with_index.filter_map do |step, index|
        text = presence(step['text'])
        next if text.blank?

        number = step['number'].presence || (index + 1)
        compact(
          'number' => number.to_i,
          'label' => presence(step['label']),
          'text' => text,
          'image_alt' => (Array(step['images']).any? ? STEP_IMAGE_ALT.call(number) : nil),
          'image_url' => presence(step['image_url'])
        )
      end
    end

    def sections(sections)
      Array(sections).filter_map do |section|
        text = text_list(section['text'])
        heading = presence(section['heading'])
        next if text.empty? && heading.blank?

        compact('heading' => heading, 'text' => text)
      end
    end

    def nutrition(tables)
      Array(tables).filter_map do |table|
        values = Array(table['values']).filter_map do |value|
          label = presence(value['label'])
          next if label.blank?

          compact('label' => label, 'value' => presence(value['value']), 'unit' => presence(value['unit']))
        end
        next if values.empty?

        compact('title' => presence(table['title']), 'values' => values)
      end
    end

    def text_list(value)
      Array(value).map { |item| presence(item) }.compact
    end

    def presence(value)
      value.is_a?(String) ? value.strip.presence : value
    end

    def compact(hash)
      hash.reject { |_key, value| value.nil? || (value.respond_to?(:empty?) && value.empty?) }
    end
  end
end
