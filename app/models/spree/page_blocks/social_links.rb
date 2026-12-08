module Spree
  module PageBlocks
    class SocialLinks < Spree::PageBlock
      NETWORKS = %w[telegram youtube tiktok instagram facebook].freeze

      PROFILE_URLS = {
        'telegram' => 'https://t.me/%s',
        'youtube' => 'https://www.youtube.com/@%s',
        'tiktok' => 'https://www.tiktok.com/@%s',
        'instagram' => 'https://www.instagram.com/%s',
        'facebook' => 'https://www.facebook.com/%s'
      }.freeze

      ICON_SIZES = { 'small' => 20, 'medium' => 28, 'large' => 36 }.freeze

      LABELS = {
        'telegram' => 'Telegram',
        'youtube' => 'YouTube',
        'tiktok' => 'TikTok',
        'instagram' => 'Instagram',
        'facebook' => 'Facebook'
      }.freeze

      NETWORKS.each { |network| preference network, :string }

      preference :icon_size, :string, default: 'medium'

      TEXT_ALIGNMENT_DEFAULT = 'center'
      CONTAINER_ALIGNMENT_DEFAULT = 'center'

      def profiles
        NETWORKS.filter_map do |network|
          handle = send("preferred_#{network}").to_s.strip
          next if handle.blank?

          [network, LABELS.fetch(network), profile_url(network, handle)]
        end
      end

      def icon_size_px
        ICON_SIZES.fetch(preferred_icon_size, ICON_SIZES['medium'])
      end

      def icon_name
        'share'
      end

      private

      def profile_url(network, handle)
        return handle if handle.match?(%r{\Ahttps?://}i)

        format(PROFILE_URLS.fetch(network), handle.delete_prefix('/').delete_prefix('@'))
      end
    end
  end
end
