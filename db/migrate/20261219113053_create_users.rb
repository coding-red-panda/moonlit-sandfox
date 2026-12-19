# frozen_string_literal: true

# The migration for creating the users table, allowing us to track accounts.
# Users are the bare-minimum needed for an account, and represent whoever is
# currently active on the website.
class CreateUsers < ActiveRecord::Migration[8.1]
  # Runs the migration up or down, either applying or removing the definition
  # in the method.
  def change
    create_table :users do |t|
      t.string :email, null: false
      t.string :password_digest, null: true, limit: 60
      t.string :activation_token_digest, null: true, limit: 64
      t.datetime :activation_token_expires_at, null: true
      t.datetime :registered_at, null: true
      t.timestamps

      t.index :email, unique: true
      t.index :activation_token_digest, unique: true
    end
  end
end
