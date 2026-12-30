// react-scripts 5.0.1 hardcodes its PostCSS plugin list in webpack.config.js
// and ignores postcss.config.js (`config: false`), picking the plugin by the
// now-stale `tailwind.config.js`-exists check and the old v3 plugin name
// (`tailwindcss`). Tailwind v4 moved the PostCSS plugin to `@tailwindcss/postcss`
// and dropped `tailwind.config.js`, so CRA can no longer find it unejected.
// This override replaces postcss-loader's plugin list with the v4 plugin,
// keeping postcss-flexbugs-fixes (v4 handles vendor prefixing itself, so
// postcss-preset-env/autoprefixer are no longer needed here).
const findPostcssLoaders = (rules) => {
  rules.forEach((rule) => {
    if (rule.oneOf) {
      findPostcssLoaders(rule.oneOf);
      return;
    }
    if (!Array.isArray(rule.use)) return;
    rule.use.forEach((use) => {
      const loaderPath = typeof use === 'string' ? use : use.loader;
      if (loaderPath && /postcss-loader/.test(loaderPath)) {
        use.options = {
          ...use.options,
          postcssOptions: {
            ...use.options.postcssOptions,
            config: false,
            plugins: ['@tailwindcss/postcss', 'postcss-flexbugs-fixes'],
          },
        };
      }
    });
  });
};

module.exports = {
  webpack: {
    configure: (webpackConfig) => {
      findPostcssLoaders(webpackConfig.module.rules);
      return webpackConfig;
    },
  },
};
