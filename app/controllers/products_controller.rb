class ProductsController < ApplicationController

	def welcome
		msg = "Square App is Running..."
		render json: msg
	end
  def index
    data = SquareInventoryService.new.fetch_all_products_with_inventory
    render json: data
  end
end