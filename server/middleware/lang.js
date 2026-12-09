const { langOf, translate } = require("../utils/i18n");

// Sets req.lang from Accept-Language and, for Arabic, translates the
// `message` of every JSON reply. Controllers keep writing English.
module.exports = function lang(req, res, next) {
  req.lang = langOf(req);
  res.vary("Accept-Language");
  if (req.lang === "ar") {
    const json = res.json.bind(res);
    res.json = (body) => {
      if (body && typeof body === "object" && !Array.isArray(body) && typeof body.message === "string") {
        body = { ...body, message: translate(body.message) };
      }
      return json(body);
    };
  }
  next();
};
