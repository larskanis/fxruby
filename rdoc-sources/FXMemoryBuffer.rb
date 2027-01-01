module Fox
  # This class is deprecated. Use {FXImage} methods instead.
  # Instances are returned by {FXImage#data} and can not be created directly.
  class FXMemoryBuffer

    # Return a copy of the pixel buffer, as an array of {FXColor} values [Array]
    def data; end
    alias to_a data

    # Return the size of the pixel buffer
    def size; end

    # Return the specified element (an {FXColor} value)
    def [](index); end

    # Set the specified element to _clr_.
    def []=(index, clr); end
  end
end

