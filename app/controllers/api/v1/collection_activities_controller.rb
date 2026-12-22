module Api
  module V1
    # Permite que integraciones (p. ej. los bots RPA del orquestador) registren gestiones.
    class CollectionActivitiesController < BaseController
      def create
        obligation = requested_obligation
        @activity = obligation.collection_activities.build(
          activity_params.merge(user: current_user, source: :api)
        )
        if @activity.save
          render :show, status: :created
        else
          render_validation_errors(@activity)
        end
      end

      private
        def activity_params
          attributes = params.permit(:channel, :outcome, :notes, :occurred_at, :promise_date, :promise_amount)
          dates_as_text(attributes, :occurred_at, :promise_date)
        end
    end
  end
end
