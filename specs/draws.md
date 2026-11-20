# Draws

Build goals, ordered by importance.

### 1. Plan set with several sheets
**Goal** Compile a plan set PDF of several sheets into the project's presentation role: cover with stage stamp, line perspectives in the room, floor plan with appliance codes, elevations with main dimensions, right column with appliances, accessories and materials, title block with company identity, moodboard as labelled material collage.
**Done when** compiling a sample project writes one PDF with these sheets into the presentation role, in 30 minutes of work from an empty variant.
**Not** No millimetre checks: type values are start values, the commissioned joinery does the millimetre.

### 2. Plan quality measured on the PDF
**Goal** Check plan quality on the PDF: line weights and font sizes taken from the vectors against the reference PDF.
**Done when** one command compares a compiled plan set with the reference and lists deviating line weights and font sizes.

### 3. Port and portal surfaces
**Goal** Give the left column of the editors a port: top "sent in" (parts from stashes, mail, files and web, as tiles to drag onto the sheet), bottom "pass on" (project, mail draft, stash, PDF); while dragging, portal surfaces appear, also in the stashes, and drop a part straight into a target; each drop is a fact part → target. Port and portal surface are Chrome components with the states resting, approaching, accepting, dropped.
**Done when** dragging a stash item onto a moodboard portal places it in the moodboard and records the fact, and the component sheet shows both components in all four states.
**Not** No path from catalogue through cart and checkout to the moodboard.

### 4. Moodboard editor
**Goal** Build the moodboard editor: pages of image, material and text, labelled from catalogue data, filled through the port.
**Done when** a moodboard page with an image, a material from a stash and a text compiles into the plan set.

### 5. Estimate price in the configurator
**Goal** Show the estimator's price in the configurator.
**Done when** changing a zone in the configurator updates an estimate price with ≈ and certainty dot.

### 6. Drawing editor
**Goal** Build the drawing editor (survey, sketch and atelier in one): photo or plan as underlay, dimensions, symbols, lines and layers, electrical as a subject with its symbol set and layer; the result is a survey plan with title block that becomes the configurator's room source.
**Done when** a survey drawn on a photo becomes the room of a configurator variant.

### 7. Render editor
**Goal** Build the render editor: instant image from the view and a render job.
**Done when** the render editor produces an image of the current variant and sends a render job.

### 8. Configurator 3D and material from moodboard
**Goal** Add a 3D view to the configurator and an action that takes the material from the moodboard.
**Done when** the configurator shows the variant in 3D and taking material from a moodboard sets the material parts.

### 9. Customer setup from a pack
**Goal** Read the customer setup (templates, master pages, logo) from an installed pack instead of the bundled `draws_setup.json`, and take the kitchen pack's project layer from the project folder, with values released in the app.
**Done when** installing a different setup pack changes title block and logo, and a value in the project folder overrides the pack value after release.

### 10. Templates editable in the app
**Goal** Edit and build templates and documents in the app (Mustache, HTML, PDF): the app recognises an input, rebuilds it and makes it editable; templates for the assistant take colour palettes from moodboards, text and frames from master pages, DXF and IDML.
**Done when** an imported HTML offer template opens as editable master page and fills from a project.

### 11. Jobs to foreign tools through a pack
**Goal** Send jobs from Draws to foreign tools through a pack with a vehicle.
**Done when** a Draws job produces a handout with order ID for a named foreign tool.

### 12. No locks in Draws
**Goal** Export a PDF also at an unfitting scale and treat release status only as origin.
**Done when** a plan at an unfitting scale exports, and an unreleased value appears with its marker instead of blocking.

### 13. Own cabinets and libraries
**Goal** Let the user build his own cabinet types and libraries.
**Done when** a user-made cabinet type appears in the library and can be placed.

### 14. Every typed width becomes a segment
**Goal** Make the segment shorthand accept widths below 100 mm.
**Done when** "50 600t" yields a 50 mm filler and a 600 mm door cabinet.

### 15. Draws plate renamed
**Goal** Rename the Draws type `Part` (cabinet plate) to free the name for `Part` of the data model.
**Done when** `Sources/Draws` has no type named `Part`.
