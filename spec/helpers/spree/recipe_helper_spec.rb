require 'rails_helper'

RSpec.describe Spree::RecipeHelper, type: :helper do
  describe '#recipe_ingredient_icon' do
    {
      '2 яйця' => '🥚',
      '5 яєць' => '🥚',
      '200 г борошна' => '🌾',
      '2 ст. л. цукру' => '🍬',
      'дрібка солі' => '🧂',
      '30 мл олії' => '🫒',
      'вершкове масло 80 г' => '🧈',
      'вершки 33%' => '🥛',
      '500 г курячого філе' => '🍗',
      'сир твердий 100 г' => '🧀',
      'сироп кленовий 50 мл' => '🍯',
      'виноградный уксус' => '🍶',
      '1 лавровий лист' => '🌿',
      'sal al gusto' => '🧂',
      'salsa de tomate' => '🥫',
      'salmón 200 g' => '🐟',
      'aceite de oliva' => '🫒',
      'aceitunas negras' => '🫒',
      '1 eggplant' => '🍆',
      '3 eggs' => '🥚',
      'що завгодно інше' => '🥄'
    }.each do |text, icon|
      it "maps #{text.inspect} to #{icon}" do
        expect(helper.recipe_ingredient_icon(text)).to eq(icon)
      end
    end
  end

  describe '#recipe_ingredient_parts' do
    {
      '400 г кисломолочного сиру 5 %' => ['400 г', 'кисломолочного сиру 5 %'],
      '2 ст. л. цукру (або до смаку)' => ['2 ст. л.', 'цукру (або до смаку)'],
      '½ ч. л. розпушувача' => ['½ ч. л.', 'розпушувача'],
      '2 яйця' => ['2', 'яйця'],
      '12 шт. гвоздики' => ['12 шт.', 'гвоздики'],
      '1,5–2 ст. л. олії' => ['1,5–2 ст. л.', 'олії'],
      '50–70 g ham' => ['50–70 g', 'ham'],
      '2 cdas. de sémola' => ['2 cdas.', 'sémola'],
      '3 cloves garlic' => ['3 cloves', 'garlic'],
      'сіль до смаку' => [nil, 'сіль до смаку'],
      'salt to taste' => [nil, 'salt to taste']
    }.each do |text, (amount, name)|
      it "splits #{text.inspect}" do
        expect(helper.recipe_ingredient_parts(text)).to eq(amount: amount, name: name)
      end
    end
  end
end
