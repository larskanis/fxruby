module Fox
  #
  # A translator translates a message to another language.
  #
  class FXTranslator < FXObject

    # The application associated with this translator {FXApp}
    attr_reader :app

    #
    # Return a new translator for the application _a_ (an {FXApp} instance).
    #
    def initialize(a); end

    #
    # Translate a message.
    #
    def tr(context, message, hint=nil); end
  end
end

