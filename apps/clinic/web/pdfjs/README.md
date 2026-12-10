# pdf.js 6.5.438

Mozilla's PDF renderer (Apache-2.0), copied unchanged from the `legacy/build`,
`wasm` and `standard_fonts` folders of the npm package `pdfjs-dist@6.5.438`.

It is served from our own site because the Content-Security-Policy in
`../_headers` allows no third-party script. `lib/data/pdf_pages_web.dart` loads
it when the first PDF is previewed; nothing is fetched before that.

To update: `npm pack pdfjs-dist@<version>` and copy the same files. Then open a
PDF in a release build served with `_headers`.
