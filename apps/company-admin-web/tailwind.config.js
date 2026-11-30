/** @type {import('tailwindcss').Config} */
export default {
  content: ['./index.html', './src/**/*.{js,ts,jsx,tsx}'],
  theme: {
    screens: {
      xs: '375px',
      sm: '640px',
      md: '768px',
      lg: '1024px',
      xl: '1280px',
      '2xl': '1536px',
    },
    extend: {
      colors: {
        brand: {
          primary: '#EFD30B',
          'primary-hover': '#DFC306',
          'primary-active': '#CBB105',
          secondary: '#FEFCE8',
          'secondary-soft': '#FBF5C4',
          tertiary: '#1A1A19',
          'tertiary-hover': '#262624',
        },
        surface: {
          page: '#F9F8F4',
          card: '#FFFFFF',
          subtle: '#F2F0E8',
          border: '#E8E5D9',
        },
        ink: {
          primary: '#25251F',
          heading: '#25251F',
          secondary: '#6F6E65',
          muted: '#8C8A7E',
        },
        status: {
          success: '#16845B',
          warning: '#D97706',
          error: '#DC4444',
          info: '#315E9B',
        },
      },
      boxShadow: {
        card: '0 1px 3px rgba(26, 26, 25, 0.06), 0 1px 2px rgba(26, 26, 25, 0.04)',
        elevated: '0 8px 24px rgba(26, 26, 25, 0.08)',
      },
    },
  },
  plugins: [],
};
