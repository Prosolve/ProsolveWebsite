// Inserts a JSON-LD block before </head> in each prosolve.co.uk page (replacing any existing one).
// The Organization @id is shared with www.revup.co.uk so both sites describe the same company.
const fs = require('fs');
const path = require('path');
const site = process.argv[2];
const B = 'https://www.prosolve.co.uk/';
const org = { '@id': B + '#organization' };
const website = { '@id': B + '#website' };
const crumbs = (name, file) => ({ '@type': 'BreadcrumbList', itemListElement: [
  { '@type': 'ListItem', position: 1, name: 'Home', item: B },
  { '@type': 'ListItem', position: 2, name, item: B + file }
] });

const pages = {
  'index.html': [
    {
      '@type': 'Organization', '@id': B + '#organization',
      name: 'Prosolve Software Limited', alternateName: 'Prosolve Software',
      url: B,
      logo: B + 'assets/images/prosolve-logo.png',
      image: B + 'assets/images/og-image.jpg',
      description: 'Independent UK software developer, established in 1984, that designs, builds and supports bespoke business software and is the developer of RevUp Blaze, membership and motorsport software for car clubs, classic car clubs, motorcycle clubs and motorsport clubs.',
      foundingDate: '1984',
      email: 'info@prosolve.co.uk', telephone: '+44 1234 838965',
      address: { '@type': 'PostalAddress', streetAddress: "27 St Cuthbert's Street", addressLocality: 'Bedford', postalCode: 'MK40 3JG', addressCountry: 'GB' },
      areaServed: 'GB',
      identifier: { '@type': 'PropertyValue', propertyID: 'Companies House company number', value: '04777164' },
      vatID: 'GB491230071',
      contactPoint: [
        { '@type': 'ContactPoint', contactType: 'sales', telephone: '+44 1234 838965', email: 'info@prosolve.co.uk', areaServed: 'GB', availableLanguage: 'en-GB' },
        { '@type': 'ContactPoint', contactType: 'customer support', telephone: '+44 1234 838965', email: 'support@prosolve.co.uk', areaServed: 'GB', availableLanguage: 'en-GB' }
      ],
      knowsAbout: ['Bespoke software development', 'OpenInsight', 'Revelation Software', 'Software modernisation and integration', 'Club membership software', 'Motorsport event management software'],
      brand: { '@type': 'Brand', name: 'RevUp Blaze', url: 'https://www.revup.co.uk/' },
      sameAs: ['https://find-and-update.company-information.service.gov.uk/company/04777164']
    },
    {
      '@type': 'WebSite', '@id': B + '#website', url: B, name: 'Prosolve Software',
      description: 'Bespoke business software, OpenInsight and Revelation development, support and consultancy. UK-based, established 1984.',
      inLanguage: 'en-GB', publisher: org
    },
    {
      '@type': 'WebPage', '@id': B + '#webpage', url: B,
      name: 'Prosolve Software | Bespoke Software Development since 1984',
      isPartOf: website, about: org, inLanguage: 'en-GB'
    }
  ],
  'services.html': [
    { '@type': 'WebPage', '@id': B + 'services.html#webpage', url: B + 'services.html', name: 'Services | Prosolve Software', isPartOf: website, about: org, inLanguage: 'en-GB', breadcrumb: crumbs('Services', 'services.html') }
  ],
  'work.html': [
    { '@type': 'WebPage', '@id': B + 'work.html#webpage', url: B + 'work.html', name: 'Our Work | Prosolve Software', isPartOf: website, about: org, inLanguage: 'en-GB', breadcrumb: crumbs('Our work', 'work.html') }
  ],
  'about.html': [
    { '@type': 'AboutPage', '@id': B + 'about.html#webpage', url: B + 'about.html', name: 'About Us | Prosolve Software', isPartOf: website, about: org, mainEntity: org, inLanguage: 'en-GB', breadcrumb: crumbs('About', 'about.html') }
  ],
  'contact.html': [
    { '@type': 'ContactPage', '@id': B + 'contact.html#webpage', url: B + 'contact.html', name: 'Contact Us | Prosolve Software', isPartOf: website, about: org, inLanguage: 'en-GB', breadcrumb: crumbs('Contact', 'contact.html') }
  ]
};

for (const [file, graph] of Object.entries(pages)) {
  const p = path.join(site, file);
  let html = fs.readFileSync(p, 'utf8');
  const json = JSON.stringify({ '@context': 'https://schema.org', '@graph': graph }, null, 2);
  JSON.parse(json);
  const block = '<script type="application/ld+json">\n' + json + '\n</script>\n';
  html = html.replace(/<script type="application\/ld\+json">[\s\S]*?<\/script>\n/, '');
  if (!html.includes('</head>')) throw new Error('No </head> in ' + file);
  html = html.replace('</head>', block + '</head>');
  fs.writeFileSync(p, html);
  console.log(file + ': ' + graph.map(n => n['@type']).join(', '));
}
