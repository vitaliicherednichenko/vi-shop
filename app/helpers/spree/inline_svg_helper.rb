# frozen_string_literal: true

module Spree
  module InlineSvgHelper
    SVG_ROOT = 'app/assets/images'

    def inline_svg(name, **attributes)
      svg = Nokogiri::XML(Spree::InlineSvgHelper.source(name)).root
      raise ArgumentError, "#{name} holds no <svg> element" if svg.nil?

      attributes.each { |key, value| svg[key.to_s.tr('_', '-')] = value.to_s }
      svg.to_xml.html_safe
    end

    class << self
      def source(name)
        return read(name) if Rails.application.config.enable_reloading

        @sources ||= Concurrent::Map.new
        @sources.compute_if_absent(name) { read(name) }
      end

      private

      def read(name)
        root = Rails.root.join(SVG_ROOT)
        path = Pathname.new(File.expand_path(name, root))
        raise ArgumentError, "no such SVG: #{SVG_ROOT}/#{name}" unless path.to_s.start_with?("#{root}/") && path.file?

        path.read
      end
    end
  end
end
