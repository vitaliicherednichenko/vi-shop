# Wires Spree::PageContentTranslations into the page builder models.
#
# Preference readers are wrapped per concrete class because `preference` defines
# each `preferred_x` reader with define_method on the class that declares it —
# there is no single reader to override. Names that can never hold copy (colours,
# alignments, sizes, URLs) are skipped so the lookup stays cheap; the rest are
# wrapped without checking the declared type, because reading a preference's type
# needs an instance, and instantiating an ActiveRecord class here would touch the
# database while the app is still booting (asset precompile has no database).
# Spree::PageContentTranslations.call returns anything that is not a String
# untouched, so wrapping an integer preference costs a type check and nothing else.
module Spree
  module PageBuilderTranslations
    SKIPPED_PREFERENCES = /
      colou?r | align | size | url | style | width | height | padding | justify |
      layout | position | transparency | font | image | video | icon | direction |
      target | token | separated | \A(telegram|youtube|tiktok|instagram|facebook)\z |
      _id\z | _ids\z
    /xi

    module RichText
      def text
        Spree::PageContentTranslations.translate_rich_text(super)
      end
    end

    module LinkLabel
      def label
        Spree::PageContentTranslations.call(super)
      end
    end

    class << self
      def apply_all!
        page_builder_classes.each { |klass| apply_preferences!(klass) }

        apply_once!(Spree::PageSection, RichText)
        apply_once!(Spree::PageBlock, RichText)
        apply_once!(Spree::PageLink, LinkLabel)
      end

      private

      def page_builder_classes
        [
          *Spree.page_builder.page_sections,
          *Spree.page_builder.page_blocks,
          *Spree::PageSection.descendants,
          *Spree::PageBlock.descendants,
          'Spree::PageBlocks::SocialLinks'
          # Re-resolved by name: in development the registry keeps the class objects
          # from boot, which are stale after a reload.
        ].map { |klass| klass.to_s.safe_constantize }.compact.uniq
      end

      def apply_preferences!(klass)
        names = translatable_preferences(klass)
        return if names.empty?

        apply_once!(klass, Module.new do
          names.each do |name|
            define_method(:"preferred_#{name}") { Spree::PageContentTranslations.call(super()) }
          end
        end)
      end

      def translatable_preferences(klass)
        preference_names(klass).grep_v(SKIPPED_PREFERENCES)
      end

      # Derived from the setters: `preferred_x=` exists once per preference,
      # while the readers share their prefix with preferred_x_type, _default, ...
      def preference_names(klass)
        klass.instance_methods.grep(/\Apreferred_([a-z0-9_]+)=\z/) { Regexp.last_match(1) }.uniq
      end

      # to_prepare re-runs this file on every request in development; without
      # the flag each reload would stack another copy of the module.
      def apply_once!(klass, mod)
        applied = klass.instance_variable_get(:@page_content_translations) || []
        key = mod.is_a?(Module) && mod.name ? mod.name : :preferences
        return if applied.include?(key)

        klass.prepend(mod)
        klass.instance_variable_set(:@page_content_translations, applied + [key])
      end
    end
  end
end

# Spree fills Spree.page_builder.* from the engine's after_initialize, which runs
# *after* the first to_prepare — so on boot there is nothing to wrap yet and the
# work has to wait. Later to_prepare runs (development reloads) happen on a booted
# app and can apply straight away.
if Rails.application.initialized?
  Spree::PageBuilderTranslations.apply_all!
else
  Rails.application.config.after_initialize { Spree::PageBuilderTranslations.apply_all! }
end
