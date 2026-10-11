        TopBar----------SearchSuggestionProvider
          |                         |
          |                         V
          |                ComfyBrowserRoot
          |                         |
          V                         V
    Search Text          FloatingOverlayPanel
                                    |
                                    V
            SearchSuggestionsList-----SearchSuggestionCollectionCoordinator-|
                    |                                                       |
                    V                                                       |
            SearchSuggestionScrollView                                      |
                    |                                                       |
                    V                                                       |
            SearchSuggestionCollectionView<---------------------------------|
                    |                                                       |
                    V                                                       |
            SearchSuggestionItem------SearchSuggestion----------------------|
                    |                                                       |
                    V                                                       |
            SearchSuggestionItemView (Tap + Hover)                          |
                    |                                                       |
                    V                                                       |
            SearchSuggestionRow (Content)<----------------------------------|
