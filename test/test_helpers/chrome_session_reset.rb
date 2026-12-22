require "capybara/selenium/driver"

# Capybara 3.40 limpia la sesión entre pruebas con `Storage.clearDataForOrigin` y el origen "*".
# Chrome 159 ya no acepta ese comodín ("* is not a valid URL"), así que se limpia el origen
# del servidor de pruebas, el único que visitan. Se puede quitar cuando Capybara lo corrija.
module ChromeSessionReset
  private

  def execute_cdp(cmd, params = {})
    if cmd == "Storage.clearDataForOrigin" && params[:origin] == "*"
      params = params.merge(origin: Capybara.current_session.server.base_url)
    end

    super
  end
end

Capybara::Selenium::Driver::ChromeDriver.prepend(ChromeSessionReset)
