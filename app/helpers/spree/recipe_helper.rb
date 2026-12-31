# frozen_string_literal: true

module Spree
  module RecipeHelper
    DIFFICULTY_KEYS = {
      'easy' => 'easy', 'легко' => 'easy', 'легка' => 'easy', 'лёгкая' => 'easy', 'легкая' => 'easy',
      'fácil' => 'easy', 'facil' => 'easy',
      'medium' => 'medium', 'середньо' => 'medium', 'середня' => 'medium', 'средне' => 'medium',
      'средняя' => 'medium', 'medio' => 'medium', 'media' => 'medium',
      'hard' => 'hard', 'складно' => 'hard', 'складна' => 'hard', 'сложно' => 'hard', 'сложная' => 'hard',
      'difícil' => 'hard', 'dificil' => 'hard'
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

    INGREDIENT_UNITS = %w[
      г гр грам грами грамів грамм граммов кг кілограм килограмм
      мл л літр літра литр литра
      шт штук штуки штуки.
      ст ч ложка ложки ложку
      склянка склянки стакан стакана
      зубчик зубчики зубчика зубка
      пучок пучка щепотка дрібка пакет пакетик
      g gr kg ml l oz lb
      tbsp tbsps tsp tsps cup cups pinch sprig sprigs clove cloves
      gramo gramos kilo cda cdas cdta cdtas uds ud taza tazas pizca ramita ramitas diente dientes
    ].to_set.freeze

    INGREDIENT_NUMBER = '\d+(?:[.,]\d+)?\s*[½⅓⅔¼¾⅕⅖⅗⅘⅙⅚⅛⅜⅝⅞]?|[½⅓⅔¼¾⅕⅖⅗⅘⅙⅚⅛⅜⅝⅞]'
    INGREDIENT_QUANTITY = /\A\s*(?:#{INGREDIENT_NUMBER})(?:\s*[-–—\/]\s*(?:#{INGREDIENT_NUMBER}))?/

    def recipe_ingredient_parts(text)
      source = text.to_s.strip
      match = INGREDIENT_QUANTITY.match(source)
      return { amount: nil, name: source } if match.nil?

      amount = [match[0].strip]
      rest = source[match.end(0)..].to_s.strip

      while amount.size < 4
        token = rest[/\A\S+/]
        break if token.nil? || !INGREDIENT_UNITS.include?(token.downcase.delete_suffix('.'))

        amount << token
        rest = rest[token.length..].to_s.lstrip
      end

      rest = rest.sub(/\A(?:de|of)\s+/i, '')
      { amount: amount.join(' '), name: rest.presence || source }
    end

    INGREDIENT_ICONS = [
      ['🍆', %w[баклажан eggplant aubergin berenjen]],
      ['🫒', %w[олив aceitun olive соняшников соняшникова подсолнечн рослинн растительн кунжут sesam]],
      ['🧈', %w[вершков сливочн butter mantequill масл]],
      ['🫒', %w[олі олій oil aceite]],
      ['🥫', %w[соус sauce salsa кетчуп ketchup майонез mayones томатна\ паста горчиц гірчиц mustard mostaza]],
      ['🍶', %w[оцет оцт уксус vinegar vinagre соєв соев soy]],
      ['🍯', %w[сироп syrup jarabe мед мёд miel honey]],
      ['🥚', %w[яйц яєц яиц желт жовт яєчн яичн egg huevo yema]],
      ['🧀', %w[сир сыр твор творог cheese queso requesón requeson рикот ricotta моцарел mozzarell пармезан parmes фета feta бринз]],
      ['🥛', %w[молок milk leche вершки сливк сметан cream crema nata йогурт yogur кефір кефир]],
      ['🌾', %w[борошн мук flour harina крохмал крахмал starch almidón almidon манк манн semol sémol висівк отруб]],
      ['🍬', %w[цукор цукр сахар sugar azúcar azucar пудр]],
      ['🌶️', %w[перец перц перець pepper pimient chili chile guindilla паприк paprik]],
      ['🧅', %w[цибул лук onion cebol scallion leek порей]],
      ['🧄', %w[часник чеснок garlic ajo]],
      ['🥕', %w[морк carrot zanahoria]],
      ['🍅', %w[помідор томат tomat]],
      ['🥔', %w[картопл картоф potato patata]],
      ['🥒', %w[огірк огурц cucumber pepino кабач zucchini calabac]],
      ['🥬', %w[капуст cabbage repollo редис редьк дайкон radish rábano rabano селер сельдер celery apio шпинат spinach espinaca салат lettuce
                lechuga брокол broccol brócol спарж espárrago esparrago asparagus]],
      ['🍄', %w[гриб mushroom seta champi печериц шампіньйон шампиньон]],
      ['🍗', %w[куряч куриц курк курин chicken pollo індич индейк turkey pavo]],
      ['🥩', %w[яловичин говядин свинин телятин теляти ternera beef pork cerdo carne м'яс м’яс мяс фарш бекон bacon panceta шинк ветчин ham jamón
                jamon ковбас колбас sausage]],
      ['🐟', %w[риб рыб fish pescado лосос salmon salmón тунц тунец atún atun кревет shrimp gamba хек merluz hake оселедец оселедц сельд herring
                arenque карп короп carp карас скумбр mackerel caball]],
      ['🌽', %w[кукурудз кукуруз corn maíz maiz]],
      ['🫘', %w[квасол фасол bean frijol judía нут chickpea garbanzo сочевиц чечевиц lentil lenteja горох горош pea guisante]],
      ['🍚', %w[рис rice arroz гречк buckwheat кус-кус couscous булгур bulgur кіноа киноа quinoa круп]],
      ['🍝', %w[макарон pasta спагет spaghetti локшин лапш noodle fideo]],
      ['🍫', %w[шоколад chocolate какао cacao cocoa]],
      ['🥥', %w[кокос coconut coco]],
      ['🥣', %w[вівсян овсян oat avena пластівц хлопь copos гранол granola мюслі мюсли muesli]],
      ['🍋', %w[лимон lemon limón limon лайм lime цедр ralladura]],
      ['🍊', %w[апельсин orange naranja мандарин]],
      ['🍎', %w[яблук яблок apple manzana груш pear pera]],
      ['🍌', %w[банан banana plátano platano]],
      ['🍓', %w[полуниц клубник strawberry fresa ягод berry baya малин raspberry frambuesa чорниц черник обліпих облепих]],
      ['🍇', %w[виноград grape uva родзинк изюм raisin pasas]],
      ['🌰', %w[горіх орех nut nuez мигдал миндал almond almendra фундук avellana арахіс арахис peanut cacahuete]],
      ['🫧', %w[розпушувач разрыхлител дріжд дрожж yeast levadura сода soda baking желатин gelatin]],
      ['🌿', %w[зелен петрушк кріп укроп parsley perejil eneldo базилік базилик basil albahaca кінз кинз cilantro кроп dill bay laurel allspice
                гвоздик clove clavo коріандр кориандр coriander імбир имбир ginger jengibre куркум turmeric м'ят м’ят мят mint menta розмарин
                rosemary тим'ян тим’ян тимьян thyme лавров herb hierba спец пряно spice especia орегано orégano oregano материнк корич кориц
                cinnamon canela ваніл ванил vanilla vainilla]],
      ['🍷', %w[вин wine vino конья cognac]],
      ['🍞', %w[хліб хлеб bread pan сухар батон тост toast лаваш lavash]],
      ['🧂', %w[сіль соль сол salt sal]],
      ['💧', %w[вод water agua квас kvas окроп кип'ят кипят]],
    ].map { |icon, keys| [icon, /(?<![[:alpha:]])(?:#{keys.map { |key| Regexp.escape(key) }.join('|')})/] }.freeze

    INGREDIENT_ICON_FALLBACK = '🥄'

    def recipe_ingredient_icon(text)
      needle = text.to_s.downcase
      INGREDIENT_ICONS.find { |_icon, pattern| pattern.match?(needle) }&.first || INGREDIENT_ICON_FALLBACK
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
