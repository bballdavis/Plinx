import Link from '@docusaurus/Link';
import useDocusaurusContext from '@docusaurus/useDocusaurusContext';
import useBaseUrl from '@docusaurus/useBaseUrl';
import Layout from '@theme/Layout';
import styles from './index.module.css';

const highlights = [
  ['Parent-managed', 'Choose libraries, profiles, ratings, and settings with a parent gate.'],
  ['Your own library', 'Plays the movies, shows, and videos on your own Plex or Jellyfin server. Plinx has no content of its own.'],
  ['Private by default', 'No analytics, crash reporting, or usage tracking from Plinx.'],
];

// The art in /home is drawn by scripts/release/frame_site_art.mjs from the in-app sample library; the video is
// the demo video of scripts/release/render_demo_video.mjs, made smaller for the web (see scripts/README.md).
export default function Home() {
  const {siteConfig} = useDocusaurusContext();

  return (
    <Layout title="Family media, thoughtfully managed" description={siteConfig.tagline}>
      <main className={styles.page}>
        <section className={styles.hero}>
          <img className={styles.wall} src={useBaseUrl('home/wall.jpg')} alt="" aria-hidden="true" />
          <div className={styles.heroContent}>
            <img className={styles.logo} src={useBaseUrl('plinx-lockup-on-dark.svg')} alt="Plinx" />
            <p className={styles.tag}>For iPhone, iPad, and Apple TV</p>
            <h1>Family media, thoughtfully managed.</h1>
            <p className={styles.lede}>
              Plinx is a parent-managed player for the Plex or Jellyfin library your family already has, with iPhone and iPad downloads and optional requests through Seerr and Youtarr.
            </p>
            <div className={styles.actions}>
              <Link className={`${styles.button} ${styles.primary}`} to="/docs/user/getting-started">Explore the guide</Link>
              <Link className={`${styles.button} ${styles.secondary}`} to="/docs/development/setup">Build from source</Link>
            </div>
          </div>
          <img
            className={styles.heroDevice}
            src={useBaseUrl('home/phone-home.webp')}
            width={850}
            height={1650}
            alt="Plinx Home on iPhone, showing the sample library's shows, movies and learning videos"
          />
        </section>

        <section className={styles.band}>
          <div className={styles.cards}>
            {highlights.map(([title, body]) => (
              <article className={styles.card} key={title}>
                <h2>{title}</h2>
                <p>{body}</p>
              </article>
            ))}
          </div>
        </section>

        <section className={`${styles.band} ${styles.watch}`}>
          <p className={styles.tag}>See it in use</p>
          <h2>Half a minute with Plinx.</h2>
          <video
            className={styles.video}
            controls
            playsInline
            preload="none"
            poster={useBaseUrl('home/demo-poster.jpg')}
            width={1280}
            height={720}
            aria-label="Plinx in use on iPhone: Home, playing a film, asking a grown-up for a movie, search, and the parental controls. The video has no sound."
          >
            <source src={useBaseUrl('home/demo.mp4')} type="video/mp4" />
          </video>
          <p className={styles.note}>Recorded in the sample library that comes with the app. No sound.</p>
        </section>

        <section className={`${styles.band} ${styles.feature}`}>
          <img
            className={styles.featureDevice}
            src={useBaseUrl('home/phone-ask.webp')}
            width={850}
            height={1650}
            loading="lazy"
            alt="A movie's page on iPhone, with its one button, Ask a grown-up, enlarged"
          />
          <div className={styles.featureText}>
            <p className={styles.tag}>Optional Seerr integration</p>
            <h2>Kids ask. You decide.</h2>
            <p>
              Link a child's profile to your Seerr server and Discover shows
              movies and shows within the family's rating limits. A child can
              only ask for one. Every request waits for you in Seerr, and
              nothing is added until a grown-up approves it.
            </p>
            <Link className={styles.more} to="/docs/user/parent-guide#seerr-requests">Set up Seerr requests →</Link>
          </div>
        </section>

        <section className={`${styles.band} ${styles.feature} ${styles.reversed}`}>
          <img
            className={styles.featureDevice}
            src={useBaseUrl('home/phone-videos.webp')}
            width={850}
            height={1650}
            loading="lazy"
            alt="The Discover tab on iPhone, with sample videos and channels from a Youtarr service"
          />
          <div className={styles.featureText}>
            <p className={styles.tag}>Optional Youtarr integration</p>
            <h2>Parent-approved video discovery, inside Plinx.</h2>
            <p>
              Connect a parent-managed Youtarr service to add a Discover tab,
              browse eligible channels, review video details, send requests,
              and follow request status. Plinx applies the active rating policy
              again on-device and keeps external links out of kid-facing screens.
            </p>
            <Link className={styles.more} to="/docs/user/youtarr">Explore the Youtarr guide →</Link>
          </div>
        </section>

        <section className={`${styles.band} ${styles.feature}`}>
          <img
            className={styles.featureDevice}
            src={useBaseUrl('home/phone-limits.webp')}
            width={850}
            height={1650}
            loading="lazy"
            alt="Parental controls on iPhone, with the movie and TV rating limits enlarged"
          />
          <div className={styles.featureText}>
            <p className={styles.tag}>For parents</p>
            <h2>Clear controls without the clutter.</h2>
            <p>Learn how profile selection, content ratings, library visibility, playback controls, and offline access work together.</p>
            <Link className={styles.more} to="/docs/user/parent-guide">Read the parent guide →</Link>
          </div>
        </section>

        <section className={`${styles.band} ${styles.wide}`}>
          <img
            className={styles.wideDevice}
            src={useBaseUrl('home/tablet-home.webp')}
            width={1770}
            height={1409}
            loading="lazy"
            alt="Plinx Home on iPad, with rows of the sample library"
          />
          <div className={styles.wideText}>
            <p className={styles.tag}>For contributors</p>
            <h2>One codebase, one safety boundary.</h2>
            <p>See how the app is layered, where every title is checked against the parent's rules, how upstream Strimr changes are ported, and which tests guard each layer.</p>
            <Link className={styles.more} to="/docs/architecture/strimr-integration">Explore the architecture →</Link>
          </div>
        </section>
      </main>
    </Layout>
  );
}
