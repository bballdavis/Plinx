// Open films by the Blender Foundation shown in the sample library's Family Movies.
//
// Each `source` is key art published on studio.blender.org under Creative Commons Attribution
// (see sources/blender/README.md). The poster crops it and sets the title in a system font: the films'
// own title logos are reserved by Blender and are not used. `focus` is the horizontal centre of the
// poster crop and `wideFocus` of the backdrop crop, as fractions of the trimmed image's width.

const credit = 'Artwork © Blender Foundation · CC BY · cropped';

export const films = [
  {id: 'big-buck-bunny', source: 'big-buck-bunny.webp', title: 'Big Buck\nBunny', focus: 0.72, panel: '#16241A', ink: '#F4F7E8', sub: '#B9E38C', credit},
  {id: 'caminandes-gran-dillama', source: 'caminandes-gran-dillama.webp', title: 'Caminandes:\nGran Dillama', focus: 0.52, panel: '#3B2313', ink: '#FFF1D6', sub: '#FFC27A', credit},
  {id: 'caminandes-llamigos', source: 'caminandes-llamigos.webp', title: 'Caminandes:\nLlamigos', focus: 0.8, wideFocus: 0.6, panel: '#22314D', ink: '#F3F8FF', sub: '#FF9C8A', credit},
  {id: 'spring', source: 'spring.webp', title: 'Spring', focus: 0.6, panel: '#13283A', ink: '#FFE9C7', sub: '#FFB067', credit},
  {id: 'wing-it', source: 'wing-it.webp', title: 'Wing It!', focus: 0.45, panel: '#1B2350', ink: '#FFFFFF', sub: '#7FE3FF', credit},
  {id: 'the-daily-dweebs', source: 'the-daily-dweebs.webp', title: 'The Daily\nDweebs', focus: 0.72, wideFocus: 0.6, panel: '#40202B', ink: '#FFEFD9', sub: '#FFA98F', credit},
  {id: 'singularity', source: 'singularity.webp', title: 'Singularity', focus: 0.62, panel: '#0C2036', ink: '#FFF6C4', sub: '#8AD8FF', credit},
];
