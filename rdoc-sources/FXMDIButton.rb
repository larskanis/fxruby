module Fox
  #
  # MDI Delete button
  #
  # ![FXMDIDeleteButton](../images/FXMDIDeleteButton.png)
  #
  class FXMDIDeleteButton < FXButton
    #
    # Constructor
    #
    def initialize(p, target=nil, selector=0, opts=FRAME_RAISED, x=0, y=0, width=0, height=0) # :yields: theMDIDeleteButton
    end
  end

  #
  # MDI Restore button
  #
  # ![FXMDIRestoreButton](../images/FXMDIRestoreButton.png)
  #
  class FXMDIRestoreButton < FXButton
    #
    # Constructor
    #
    def initialize(p, target=nil, selector=0, opts=FRAME_RAISED, x=0, y=0, width=0, height=0) # :yields: theMDIRestoreButton
    end
  end

  #
  # MDI Maximize button
  #
  # ![FXMDIMaximizeButton](../images/FXMDIMaximizeButton.png)
  #
  class FXMDIMaximizeButton < FXButton
    #
    # Constructor
    #
    def initialize(p, target=nil, selector=0, opts=FRAME_RAISED, x=0, y=0, width=0, height=0) # :yields: theMDIMaximizeButton
    end
  end

  #
  # MDI Minimize button
  #
  # ![FXMDIMinimizeButton](../images/FXMDIMinimizeButton.png)
  #
  class FXMDIMinimizeButton < FXButton
    #
    # Constructor
    #
    def initialize(p, target=nil, selector=0, opts=FRAME_RAISED, x=0, y=0, width=0, height=0) # :yields: theMDIMinimizeButton
    end
  end

  #
  # MDI Window button
  #
  # ![FXMDIWindowButton](../images/FXMDIWindowButton.png)
  #
  class FXMDIWindowButton < FXMenuButton
    #
    # Constructor
    #
    def initialize(p, pup, target=nil, selector=0, opts=0, x=0, y=0, width=0, height=0) # :yields: theMDIWindowButton
    end
  end

  #
  # MDI Window Menu
  #
  # ![FXMDIMenu](../images/FXMDIMenu.png)
  #
  class FXMDIMenu < FXMenuPane
    #
    # Construct MDI menu
    #
    def initialize(owner, target=nil); end
  end
end

