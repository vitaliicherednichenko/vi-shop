# frozen_string_literal: true

module Spree
  module RecipeHelper
    DIFFICULTY_KEYS = {
      'easy' => 'easy', 'легко' => 'easy', 'fácil' => 'easy', 'facil' => 'easy',
      'medium' => 'medium', 'середньо' => 'medium', 'средне' => 'medium', 'medio' => 'medium',
      'hard' => 'hard', 'складно' => 'hard', 'сложно' => 'hard', 'difícil' => 'hard', 'dificil' => 'hard'
    }.freeze

    def product_recipe(product)
      return unless product.respond_to?(:recipe)

      product.recipe(I18n.locale)
    end

    def recipe_step_image(product, step)
      alt = step['image_alt'].presence
      return if alt.blank?

      recipe_step_images(product)[alt]
    end

    def recipe_step_images(product)
      @recipe_step_images ||= {}
      @recipe_step_images[product.id] ||= product.media.select { |asset| asset.alt.to_s.start_with?('step:') }.index_by(&:alt)
    end

    def recipe_difficulty(value)
      key = DIFFICULTY_KEYS[value.to_s.strip.downcase]
      key ? Spree.t("storefront.recipe.difficulty_levels.#{key}") : value
    end

    def recipe_topic_taxons(product)
      product.taxons.select do |taxon|
        taxonomy = taxon.taxonomy
        taxonomy.present? && Mobility.with_locale(I18n.default_locale) { taxonomy.name } == 'Topics'
      end
    end

    NUTRITION_REFERENCES = [
      { keys: %w[кілокалор килокалор kilocalor calor energ], reference: 2000 },
      { keys: %w[білки белки protein proteín proteina], reference: 50 },
      { keys: %w[жири жиры fat grasa], reference: 70 },
      { keys: %w[вуглеводи углеводы carbohydr hidratos], reference: 260 },
      { keys: %w[клітковина клетчатка fiber fibre fibra], reference: 25 },
      { keys: %w[цукор сахар sugar azúcar azucar], reference: 90 },
      { keys: %w[сіль соль salt sal], reference: 6 },
      { keys: %w[глікемічн гликемическ glycemic glucémico glucemico], reference: 100 }
    ].freeze

    def recipe_nutrition_percentage(label, value)
      amount = value.to_s.tr(',', '.')[/-?\d+(\.\d+)?/]&.to_f
      return if amount.nil? || amount <= 0

      needle = label.to_s.downcase
      entry = NUTRITION_REFERENCES.find { |candidate| candidate[:keys].any? { |key| needle.include?(key) } }
      return if entry.nil?

      [(amount / entry[:reference] * 100).round, 100].min
    end

    def recipe_meta_items(recipe)
      [
        [Spree.t('storefront.recipe.cooking_time'), recipe['cooking_time']],
        [Spree.t('storefront.recipe.servings'), recipe['servings']],
        [Spree.t('storefront.recipe.difficulty'), recipe_difficulty(recipe['difficulty'])]
      ].select { |_label, value| value.present? }
    end
  end
end
