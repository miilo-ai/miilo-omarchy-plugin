function checkNavigationHeader(name, text) {
  if (name !== 'ui/components/NavigationHeader.qml' && /\bkind\s*:\s*['"]back['"]/.test(text))
    throw Error('Back navigation must use NavigationHeader: ' + name);
}
module.exports = {checkNavigationHeader};
