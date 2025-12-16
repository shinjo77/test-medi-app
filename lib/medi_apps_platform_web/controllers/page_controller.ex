defmodule MediAppsPlatformWeb.PageController do
  use MediAppsPlatformWeb, :controller

  def home(conn, _params) do
    render(conn, :home)
  end
end
