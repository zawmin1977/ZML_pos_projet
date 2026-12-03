# ZML POS Flutter project

Initial offline POS foundation for an apparel shop.

## Build
1. Upload the contents of this ZIP to a new GitHub repository.
2. Open Actions -> Build ZML POS APK -> Run workflow.
3. Download the ZML-POS-APK artifact after a successful run.

## Included in this first development version
- SQLite local product and sales storage
- POS product grid and cart
- Cash / other payment checkout
- Stock decrement on completed sale
- Basic sales history and total report
- Myanmar / English label toggle
- Paired Bluetooth printer selection and basic ESC/POS text receipt output

## Still requires implementation and real-device testing
Camera barcode scanning, stock receiving/adjustments, detailed profit reports, discounts, receipt raster printing for Myanmar glyph support, backup/restore, printer compatibility tests, and full UI/QA are not complete. The app is not yet a finished Loyverse-equivalent product.

Pair the 80mm printer in Android Bluetooth settings before connecting it inside ZML POS. Myanmar glyph printing depends on printer firmware/font support; this first version sends text using the printer's built-in text mode.
