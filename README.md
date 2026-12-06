# ColourThief
Steal colours to fill in your own photos!

<img width="1206" height="2622" alt="ColourThief" src="https://github.com/user-attachments/assets/d66d1507-302b-435e-a062-271d1f4b6fbf" />

## How do you play?
Download ColourThief on the [TestFlight](https://testflight.apple.com/join/y83qXFdW)
1. Upload a photo. The app will split it into colours that you have to collect, leaving you with just a grayscale husk of a pic....
2. You will be shown a colour. Point the camera at something with a similar hue. Hold it there long enough to steal the colour for yourself!
3. Fill in all of the colours of your picture
4. When you're done, your newly coloured picture is added to your stash. You can tap on them to see how they look like with certain colours removed :D

TIP: When uploading a photo, choose one that is bright and colourful. The algorithm does not split dark or monocolour photos very well, much to my frustration :(

## Why did I make this?

I wanted to learn how UIImage works under the hood, and also tinker a bit with camera feeds. I also was at a loss for what to do for the "gather" theme, I guess gathering colours is on-theme???

This was my first attempt at doing any sort of image processing myself, so the algorithms are a bit wonky/slow, but they more or less work :P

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
- [x] Show a gallery of completed pictures along with their colour palettes
- [x] Show a map of colours that the user has "stolen"
