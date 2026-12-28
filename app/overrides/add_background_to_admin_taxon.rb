class AddBackgroundToAdminTaxon
  Deface::Override.new(
    virtual_path: 'spree/admin/taxons/_form',
    name: 'add_background_to_admin_taxon',
    insert_before: "erb[loud]:contains('spree/admin/shared/seo')",
    text: <<-HTML
      <% if f.object.respond_to?(:background_image) %>
        <div class="card mb-6">
          <div class="card-header">
            <h5 class="card-title"><%= Spree.t('admin.background.title') %></h5>
          </div>
          <div class="card-body">
            <%= f.spree_file_field :background_image,
                  width: 320,
                  height: 213,
                  label: false,
                  help: Spree.t('admin.background.taxon_help') %>
          </div>
        </div>
      <% end %>
    HTML
  )
end
