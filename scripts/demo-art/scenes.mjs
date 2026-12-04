// Every original drawing of the sample library, in the order the review sheets show them.

import {libraryScenes} from './scenes-library.mjs';
import {videoScenes} from './scenes-videos.mjs';
import {discoverScenes} from './scenes-discover.mjs';

export const scenes = [...libraryScenes, ...videoScenes, ...discoverScenes];
