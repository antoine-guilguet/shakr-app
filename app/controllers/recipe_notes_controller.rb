class RecipeNotesController < ApplicationController
  before_action :authenticate_user!

  def destroy
    note = current_user.recipe_notes.find_by(id: params[:id], recipe_id: params[:recipe_id])
    message = note&.destroy ? { notice: "Note deleted." } : { alert: "Note not found." }

    redirect_to recipe_path(params[:recipe_id], tab: "notes"), **message, status: :see_other
  end
end
