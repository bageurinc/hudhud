// Ilustrasi navigasi dari desain Hudhud (Stitch).
const navIcons = <String, String>{
  'home': r'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 36 36" fill="none">
<!-- Chimney -->
<rect fill="#bd5537" height="7" rx="1.5" stroke="#80290e" stroke-width="2" width="4.5" x="23" y="7"></rect>
<!-- House Body -->
<path d="M18 7L5.5 17.5H9V29C9 30.1046 9.89543 31 11 31H25C26.1046 31 27 30.1046 27 29V17.5H30.5L18 7Z" fill="#ffc244" stroke="#80290e" stroke-linejoin="round" stroke-width="2"></path>
<!-- Warm Side Shading -->
<path d="M22 17.5H27V29C27 30.1046 26.1046 31 25 31H22V17.5Z" fill="#f9bd3d"></path>
<!-- Roof -->
<path d="M18 4.5L3.5 16.5C3.05 16.87 3.31 17.6 3.9 17.6H7.5L18 9L28.5 17.6H32.1C32.69 17.6 32.95 16.87 32.5 16.5L18 4.5Z" fill="#bd5537" stroke="#80290e" stroke-linejoin="round" stroke-width="2"></path>
<!-- Roof Highlight -->
<path d="M18 6.8L9 14.3" stroke="#ffdbd1" stroke-linecap="round" stroke-width="1.5"></path>
<!-- Door -->
<path d="M14.5 31V22.5C14.5 20.567 16.067 19 18 19C19.933 19 21.5 20.567 21.5 22.5V31H14.5Z" fill="#fdf9f4" stroke="#80290e" stroke-width="2"></path>
<!-- Doorknob -->
<circle cx="19.5" cy="25.5" fill="#7b5800" r="1.2"></circle>
<!-- Little Attic Window -->
<circle cx="18" cy="14" fill="#ffdea6" r="2" stroke="#80290e" stroke-width="1.5"></circle>
</svg>''',
  'quran': r'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 36 36" fill="none">
<!-- Book Cover Base -->
<rect fill="#008374" height="19" rx="3" stroke="#005046" stroke-width="2" width="28" x="4" y="9"></rect>
<!-- Left Page -->
<path d="M6 9.5C6 8.39543 6.89543 7.5 8 7.5H15.5C16.8807 7.5 18 8.61929 18 10V26.5C18 25.6716 17.3284 25 16.5 25H8C6.89543 25 6 24.1046 6 23V9.5Z" fill="#fdf9f4" stroke="#005046" stroke-linejoin="round" stroke-width="2"></path>
<!-- Right Page -->
<path d="M30 9.5C30 8.39543 29.1046 7.5 28 7.5H20.5C19.1193 7.5 18 8.61929 18 10V26.5C18 25.6716 18.6716 25 19.5 25H28C29.1046 25 30 24.1046 30 23V9.5Z" fill="#90f4e1" stroke="#005046" stroke-linejoin="round" stroke-width="2"></path>
<!-- Page Lines -->
<path d="M9.5 12.5H14.5M9.5 16.5H14.5M9.5 20.5H13.5" stroke="#008374" stroke-linecap="round" stroke-width="2"></path>
<path d="M21.5 12.5H26.5M21.5 16.5H26.5M22.5 20.5H26.5" stroke="#005046" stroke-linecap="round" stroke-width="2"></path>
<!-- Golden Bookmark Ribbon -->
<path d="M21 25V31.5L23 29.5L25 31.5V25" fill="#ffc244" stroke="#7b5800" stroke-linejoin="round" stroke-width="1.6"></path>
</svg>''',
  'ibadah': r'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 36 36" fill="none">
<!-- Crescent Finial -->
<path d="M18 3.5V6.5" stroke="#ffdea6" stroke-linecap="round" stroke-width="2"></path>
<circle cx="18" cy="3.5" fill="#ffc244" r="1.8" stroke="#7b5800" stroke-width="1.3"></circle>
<!-- Side Minarets -->
<rect fill="#fdf9f4" height="13" rx="1.5" stroke="#005046" stroke-width="1.8" width="4" x="5.5" y="17"></rect>
<path d="M5 17L7.5 12.5L10 17H5Z" fill="#ffc244" stroke="#7b5800" stroke-linejoin="round" stroke-width="1.6"></path>
<rect fill="#fdf9f4" height="13" rx="1.5" stroke="#005046" stroke-width="1.8" width="4" x="26.5" y="17"></rect>
<path d="M26 17L28.5 12.5L31 17H26Z" fill="#ffc244" stroke="#7b5800" stroke-linejoin="round" stroke-width="1.6"></path>
<!-- Main Dome -->
<path d="M18 6.5C13 10.5 10 14 10 18H26C26 14 23 10.5 18 6.5Z" fill="#ffc244" stroke="#7b5800" stroke-linejoin="round" stroke-width="2"></path>
<!-- Dome Highlight -->
<path d="M16.5 9.5C14.5 11.5 13.5 13.5 13 15.5" stroke="#ffdea6" stroke-linecap="round" stroke-width="1.8"></path>
<!-- Main Mosque Base -->
<rect fill="#ffffff" height="12" rx="2" stroke="#005046" stroke-width="2" width="18" x="9" y="18"></rect>
<!-- Terracotta Arch Door -->
<path d="M14.5 30V24C14.5 22.067 16.067 20.5 18 20.5C19.933 20.5 21.5 22.067 21.5 24V30H14.5Z" fill="#bd5537" stroke="#80290e" stroke-width="1.8"></path>
</svg>''',
  'liga': r'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 36 36" fill="none">
<!-- Left & Right Handles -->
<path d="M10 9.5H6.5C5.39543 9.5 4.5 10.3954 4.5 11.5V14C4.5 16.7614 6.73858 19 9.5 19H11" stroke="#7b5800" stroke-linecap="round" stroke-width="2.2"></path>
<path d="M26 9.5H29.5C30.6046 9.5 31.5 10.3954 31.5 11.5V14C31.5 16.7614 29.2614 19 26.5 19H25" stroke="#7b5800" stroke-linecap="round" stroke-width="2.2"></path>
<!-- Trophy Cup -->
<path d="M10 7H26V15.5C26 19.9183 22.4183 23.5 18 23.5C13.5817 23.5 10 19.9183 10 15.5V7Z" fill="#ffc244" stroke="#7b5800" stroke-linejoin="round" stroke-width="2"></path>
<!-- Cup Shading -->
<path d="M20 7H26V15.5C26 19.5 23.1 22.8 19.3 23.4C20.5 21.5 21.5 18.5 21.5 15.5V7Z" fill="#f9bd3d"></path>
<!-- Specular Highlight -->
<path d="M13 10V15.5" stroke="#ffdea6" stroke-linecap="round" stroke-width="2"></path>
<!-- Center Star -->
<path d="M18 11L19.1 13.3L21.6 13.6L19.8 15.4L20.2 17.9L18 16.7L15.8 17.9L16.2 15.4L14.4 13.6L16.9 13.3L18 11Z" fill="#fdf9f4" stroke="#7b5800" stroke-linejoin="round" stroke-width="1.2"></path>
<!-- Stem & Base -->
<path d="M18 23.5V27.5" stroke="#7b5800" stroke-width="2.5"></path>
<rect fill="#bd5537" height="4" rx="1.5" stroke="#80290e" stroke-width="2" width="14" x="11" y="27"></rect>
</svg>''',
  'account': r'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 36 36" fill="none">
<!-- Avatar Circle -->
<circle cx="18" cy="18" fill="#ffdbd1" r="13.5" stroke="#80290e" stroke-width="2"></circle>
<!-- Shoulders / Shirt -->
<path d="M8.5 27.5C10.5 23.2 14 21.5 18 21.5C22 21.5 25.5 23.2 27.5 27.5C25.1 30 21.7 31.5 18 31.5C14.3 31.5 10.9 30 8.5 27.5Z" fill="#bd5537" stroke="#80290e" stroke-linejoin="round" stroke-width="2"></path>
<!-- Head -->
<circle cx="18" cy="15" fill="#ffdea6" r="5.5" stroke="#80290e" stroke-width="2"></circle>
<!-- Friendly Eyes & Smile -->
<circle cx="16" cy="14.5" fill="#3b0a00" r="1"></circle>
<circle cx="20" cy="14.5" fill="#3b0a00" r="1"></circle>
<path d="M16.2 17C16.8 17.8 19.2 17.8 19.8 17" stroke="#3b0a00" stroke-linecap="round" stroke-width="1.4"></path>
<!-- Rosy Cheeks -->
<circle cx="14.3" cy="16" fill="#ffb5a0" r="1.1"></circle>
<circle cx="21.7" cy="16" fill="#ffb5a0" r="1.1"></circle>
</svg>''',
};
