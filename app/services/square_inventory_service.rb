require 'square'

class SquareInventoryService
  def initialize
    @client = Square::Client.new(
      token: ENV['SQUARE_ACCESS_TOKEN'],
      base_url: Square::Environment::PRODUCTION
      # base_url: Square::Environment::SANDBOX
    )
  end

  def fetch_all_products_with_inventory
    catalog = fetch_catalog_items
    
    # Exit early if no products exist to avoid unnecessary API calls
    return [] if catalog.empty?

    inventory = fetch_inventory_counts
    merge_data(catalog, inventory)
  rescue Square::Errors::ApiError => e
    Rails.logger.error "Square API Error: #{e.message}"
    []
  end

  private

  def fetch_catalog_items
    response = @client.catalog.list(types: 'ITEM')
    response.objects || []
  end

  def fetch_inventory_counts
    ids = fetch_location_ids
    return [] if ids.empty?

    # Using the verified v44.0.1 method name
    response = @client.inventory.batch_retrieve_inventory_counts(
      body: {
        location_ids: ids
      }
    )
    response.counts || []
  end

  def fetch_location_ids
    response = @client.locations.list
    # response.locations is an Array, so we map over it to get the IDs
    response.locations&.map(&:id) || []
  end

  def merge_data(catalog, inventory)
    catalog.flat_map do |item|
      variations = item.item_data&.variations || []

      variations.map do |variation|
        # Filter inventory counts for this specific variation
        counts = inventory.select { |inv| inv.catalog_object_id == variation.id }

        {
          product_id: item.id,
          name: item.item_data&.name,
          variation_id: variation.id,
          total_stock: counts.sum { |c| c.quantity.to_f }.to_i,
          locations: counts.map do |c|
            {
              location_id: c.location_id,
              quantity: c.quantity.to_i
            }
          end
        }
      end
    end
  end
end