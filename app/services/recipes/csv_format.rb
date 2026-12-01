# frozen_string_literal: true

module Recipes
  module CSVFormat
    LIST_KEYS = %i[intro ingredients steps tips nutrition].freeze
    SCALAR_KEYS = %i[servings cooking_time difficulty rating source_url seo_title seo_description seo_keywords].freeze
    INLINE_LIST_KEYS = %i[cuisine].freeze
    KEYS = (LIST_KEYS + SCALAR_KEYS + INLINE_LIST_KEYS).freeze

    GROUP_PREFIX = '## '
    IMAGE_SEPARATOR = ' | '

    module_function

    def parse(attrs)
      recipe = Payload.compact(
        'intro' => lines(attrs[:intro]),
        'servings' => Payload.presence(attrs[:servings]),
        'cooking_time' => Payload.presence(attrs[:cooking_time]),
        'difficulty' => Payload.presence(attrs[:difficulty]),
        'ingredient_groups' => parse_groups(attrs[:ingredients]) { |items| { 'items' => items } },
        'steps' => parse_steps(attrs[:steps]),
        'sections' => parse_groups(attrs[:tips], keep_title_only: true) { |text| { 'text' => text } },
        'nutrition' => parse_nutrition(attrs[:nutrition]),
        'rating' => Payload.presence(attrs[:rating]),
        'cuisine' => inline_list(attrs[:cuisine]),
        'source_url' => Payload.presence(attrs[:source_url]),
        'seo_title' => Payload.presence(attrs[:seo_title]),
        'seo_description' => Payload.presence(attrs[:seo_description]),
        'seo_keywords' => Payload.presence(attrs[:seo_keywords])
      )
      recipe.presence
    end

    def dump(recipe)
      recipe = recipe.to_h.stringify_keys
      {
        intro: Array(recipe['intro']).join("\n"),
        servings: recipe['servings'],
        cooking_time: recipe['cooking_time'],
        difficulty: recipe['difficulty'],
        ingredients: dump_groups(recipe['ingredient_groups'], 'group', 'items'),
        steps: dump_steps(recipe['steps']),
        tips: dump_groups(recipe['sections'], 'heading', 'text'),
        nutrition: dump_nutrition(recipe['nutrition']),
        rating: recipe['rating'],
        cuisine: Array(recipe['cuisine']).join(', '),
        source_url: recipe['source_url'],
        seo_title: recipe['seo_title'],
        seo_description: recipe['seo_description'],
        seo_keywords: recipe['seo_keywords']
      }
    end

    def parse_groups(value, keep_title_only: false)
      groups = []
      lines(value).each do |line|
        if line.start_with?(GROUP_PREFIX)
          groups << { 'title' => line.delete_prefix(GROUP_PREFIX).strip, 'items' => [] }
        else
          groups << { 'title' => nil, 'items' => [] } if groups.empty?
          groups.last['items'] << line
        end
      end

      groups.filter_map do |group|
        next if group['items'].empty? && !(keep_title_only && group['title'].present?)

        title = group['title']
        body = yield(group['items'])
        Payload.compact(body.key?('items') ? { 'group' => title } : { 'heading' => title }).merge(body)
      end
    end

    def parse_steps(value)
      lines(value).each_with_index.map do |line, index|
        text, image = line.split(IMAGE_SEPARATOR, 2).map { |part| part.to_s.strip }
        Payload.compact('number' => index + 1, 'text' => text, 'image_url' => Payload.presence(image))
      end
    end

    def parse_nutrition(value)
      tables = parse_groups(value) { |items| { 'values' => nutrition_values(items) } }
      tables = tables.map { |table| table.transform_keys('heading' => 'title') }
      tables.reject { |table| table['values'].blank? }
    end

    def nutrition_values(items)
      items.filter_map do |item|
        label, rest = item.split(':', 2)
        next if rest.blank?

        amount, unit = rest.strip.split(/\s+/, 2)
        Payload.compact('label' => label.strip, 'value' => amount, 'unit' => unit)
      end
    end

    def dump_groups(groups, title_key, items_key)
      Array(groups).flat_map do |group|
        group = group.to_h.stringify_keys
        header = group[title_key].present? ? ["#{GROUP_PREFIX}#{group[title_key]}"] : []
        header + Array(group[items_key])
      end.join("\n")
    end

    def dump_steps(steps)
      Array(steps).map do |step|
        step = step.to_h.stringify_keys
        [step['text'], step['image_url']].compact_blank.join(IMAGE_SEPARATOR)
      end.join("\n")
    end

    def dump_nutrition(tables)
      Array(tables).flat_map do |table|
        table = table.to_h.stringify_keys
        header = table['title'].present? ? ["#{GROUP_PREFIX}#{table['title']}"] : []
        header + Array(table['values']).map do |value|
          value = value.to_h.stringify_keys
          "#{value['label']}: #{[value['value'], value['unit']].compact_blank.join(' ')}"
        end
      end.join("\n")
    end

    def lines(value)
      value.to_s.split("\n").map(&:strip).reject(&:blank?)
    end

    def inline_list(value)
      value.to_s.split(',').map(&:strip).reject(&:blank?)
    end
  end
end
