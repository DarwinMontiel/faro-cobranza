class ApplicationRecord < ActiveRecord::Base
  primary_abstract_class

  # Tope de las columnas de dinero, decimal(15, 2).
  MAX_MONEY = 10**13
end
