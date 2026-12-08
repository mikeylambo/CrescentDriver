// Loads the v0.5 browser prototype headless (DOM stubbed) and exposes window.CrescentLab.
require('./stub.js');
const fs = require('fs');
const path = require('path');
const html = fs.readFileSync(path.join(__dirname, '../../docs/prototypes/crescent-driver-v0.5.html'), 'utf8');
const js = html.split('<script>')[1].split('</script>')[0];
eval(js + ';global.Lab=window.CrescentLab;');
module.exports = Lab;
