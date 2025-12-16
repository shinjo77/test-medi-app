defmodule MediAppsPlatform.Accounts.User.Senders.SendNewUserConfirmationEmailTest do
  use MediAppsPlatform.DataCase, async: true

  import Swoosh.TestAssertions

  alias MediAppsPlatform.Accounts.User.Senders.SendNewUserConfirmationEmail

  describe "send/3" do
    test "sends a confirmation email to the user" do
      user = %{email: "test@example.com"}
      token = "test_token_12345"

      SendNewUserConfirmationEmail.send(user, token, %{})

      # Assert email was sent
      assert_email_sent(
        from: {"noreply", "noreply@example.com"},
        to: "test@example.com",
        subject: "Confirm your email address"
      )
    end

    test "includes the confirmation link in the email body" do
      user = %{email: "test@example.com"}
      token = "test_token_12345"

      SendNewUserConfirmationEmail.send(user, token, %{})

      # Verify the email contains the confirmation link
      assert_email_sent(fn email ->
        email.html_body =~ "Click this link to confirm your email:" and
          email.html_body =~ "/confirm_new_user/#{token}" and
          email.html_body =~ "http"
      end)
    end

    test "delivers the email through the mailer" do
      user = %{email: "user@example.com"}
      token = "another_token"

      # Should not raise an error
      SendNewUserConfirmationEmail.send(user, token, %{})

      # Verify exactly one email was sent
      assert_email_sent()
    end

    test "formats email address correctly" do
      user = %{email: "recipient@example.com"}
      token = "token123"

      SendNewUserConfirmationEmail.send(user, token, %{})

      # Assert the to field is properly formatted
      assert_email_sent(to: "recipient@example.com")
    end
  end
end
