# frozen_string_literal: true

namespace :vi do
  namespace :recipes do
    desc 'Import scraped recipes as products (PATH=../scraper/data LIMIT=10 CATEGORIES=deserty,salati SKIP_IMAGES=1 STATUS=draft)'
    task import: :environment do
      result = ScraperRecipeImporter.new(
        ENV['PATH_TO_RECIPES'].presence || ENV['RECIPES_PATH'].presence,
        limit: ENV['LIMIT'].presence,
        categories: ENV['CATEGORIES'].to_s.split(','),
        attach_images: ENV['SKIP_IMAGES'].blank?,
        status: ENV['STATUS'].presence
      ).call

      puts result.summary
      result.errors.first(20).each { |error| puts "  #{error}" }
    end

    desc 'Add the Recipe section to every existing Product Details page (idempotent)'
    task install_section: :environment do
      added = 0
      skipped = 0

      Spree::Pages::ProductDetails.find_each do |page|
        if page.sections.exists?(type: 'Spree::PageSections::Recipe')
          skipped += 1
          next
        end

        section = page.sections.create!(type: 'Spree::PageSections::Recipe')

        anchor = page.sections.find_by(type: 'Spree::PageSections::ProductDetails')
        section.insert_at(anchor.position + 1) if anchor

        added += 1
        puts "  + page ##{page.id} (#{page.pageable_type} ##{page.pageable_id})"
      end

      puts "Recipe section: #{added} added, #{skipped} already present"
    end
  end
end
