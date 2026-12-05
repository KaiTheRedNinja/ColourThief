# ColourThief
Steal colours to fill in your own photos!

## The idea
1. Upload a picture, the game will determine the top N colours in it
2. Using the camera, find areas with similar colours to steal them for your image
3. Fill in all of the colours of your picture!

## Todo list
- [x] Open picture in the app
- [x] Downscale the image to something manageable?
- [x] Get the top N colours (possibly a range of colours? Probably using HSR)
  - [ ] Improve this algorithm
- [x] Split the image into each colour so we can render them on top of each other
- [x] Camera access
- [x] Get the colour of the pixel in the middle of the screen
- [x] Compare the colour of the pixel to the one we're currently looking for
- [x] Show a list of clusters to fill, which updates as the user fills more and more
- [x] Lay each layer on top of the previous one as the user gains them
- [ ] Show a gallery of completed pictures along with their colour palettes
- [ ] Show a map of colours that the user has "stolen"
