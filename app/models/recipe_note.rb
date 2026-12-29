# Private feedback a user leaves on any recipe they can see.
class RecipeNote < ApplicationRecord
  RATINGS = (1..5)

  belongs_to :recipe
  belongs_to :user

  scope :newest_first, -> { order(created_at: :desc, id: :desc) }

  normalizes :body, with: ->(body) { body.strip }

  validates :body, presence: true, length: { maximum: 2000 }
  validates :rating, numericality: { only_integer: true, in: RATINGS }, allow_nil: true
end
