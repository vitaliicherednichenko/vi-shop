module Spree
  # Translates page builder content — section and block preferences, rich text
  # bodies and link labels — into the storefront's current locale.
  #
  # Spree has no translations for page builder content: `spree_page_sections`,
  # `spree_page_blocks` and `spree_page_links` have no translation tables and
  # their preferences live in one serialized column, so the builder stores
  # exactly one string per field for every locale.
  #
  # The phrase map here is keyed by the *source* string rather than by record
  # id on purpose. Publishing a draft replaces every section, block and link
  # with a fresh copy, so id-keyed translations would be lost on every publish.
  #
  # Edit config/locales/page_content.yml to change a translation; a string that
  # is missing from the map, or missing the current locale, is returned as is.
  module PageContentTranslations
    # Deliberately outside config/locales: I18n reads every YAML there as a locale
    # file, and this file's top-level keys are phrases, not locale codes.
    PATH = Rails.root.join('config/page_content.yml')

    # Switched on for storefront requests only (see store_controller_decorator).
    # Everywhere else — admin, console, jobs — the stored source strings are
    # returned untouched, so the page builder never saves a translation back
    # over the original and scripts keep seeing what is really in the database.
    class Current < ActiveSupport::CurrentAttributes
      attribute :enabled
    end

    class << self
      # @param value [Object]
      # @return [Object] the translation for the current locale, or the value itself
      def call(value)
        return value unless value.is_a?(String)

        lookup(value) || value
      end

      # @param value [String]
      # @return [String, nil] nil when there is nothing to translate
      def lookup(value)
        return nil unless Current.enabled
        return nil if value.blank?

        table.dig(value.strip, I18n.locale.to_s).presence
      end

      # Rich text bodies are HTML, so the translation is substituted into the
      # body rather than replacing it — that keeps the markup the editor wrote.
      #
      # @param rich_text [ActionText::RichText, nil]
      # @return [ActionText::RichText, nil]
      def translate_rich_text(rich_text)
        return rich_text if rich_text.nil? || !Current.enabled

        plain = rich_text.to_plain_text.to_s.strip
        translated = lookup(plain)
        return rich_text if translated.blank? || translated == plain

        body = substitute(rich_text.body.to_html, plain, translated)
        return rich_text if body.nil?

        ActionText::RichText.new(
          name: rich_text.name,
          record_type: rich_text.record_type,
          record_id: rich_text.record_id,
          body: body
        )
      end

      def table
        mtime = File.exist?(PATH) ? File.mtime(PATH) : nil
        @table = nil if @loaded_at != mtime
        @loaded_at = mtime
        @table ||= load_table
      end

      def reload!
        @table = nil
        @loaded_at = nil
      end

      private

      def substitute(html, plain, translated)
        replacement = ERB::Util.html_escape(translated).to_s

        if html.include?(plain)
          html.sub(plain) { replacement }
        else
          escaped = ERB::Util.html_escape(plain).to_s
          html.include?(escaped) ? html.sub(escaped) { replacement } : nil
        end
      end

      def load_table
        return {} unless File.exist?(PATH)

        raw = YAML.safe_load_file(PATH) || {}
        raw.each_with_object({}) do |(source, translations), memo|
          next unless translations.is_a?(Hash)

          memo[source.to_s.strip] = translations.transform_keys(&:to_s).transform_values(&:to_s)
        end
      rescue Psych::SyntaxError => e
        Rails.logger.error("[page_content] #{PATH} is not valid YAML: #{e.message}")
        {}
      end
    end
  end
end
