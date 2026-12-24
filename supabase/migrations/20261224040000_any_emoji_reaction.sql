-- Any emoji as a reaction.
--
-- Until now `type` could only be one of four words: fire, heart, sleepy, poop.
-- Those stay, so every old reaction keeps working. New: `type` may also hold
-- one emoji, for example 🦋. Letters, numbers, longer text and two emojis in a
-- row are refused here, whatever the app sends.
--
-- Still one reaction per person per post: the table already has
-- unique (user_id, post_id), and this doesn't touch it.

-- True when `t` is exactly one emoji.
--
-- One emoji can be several characters in a row, which is why this isn't just
-- "length = 1". The invisible helpers are:
--   U+FE0F  "show it in colour"      ❤ + FE0F           = ❤️
--   U+200D  joins emojis into one    👩 + 200D + 🚀      = 👩‍🚀
--   skin tones 🏻 to 🏿              👍 + 🏽             = 👍🏽
create or replace function public.is_one_emoji(t text)
returns boolean
language plpgsql
immutable
set search_path = ''
as $$
declare
  -- in colour on their own. The last range is the block kept for new emojis,
  -- so most emojis from future iPhones work without another migration.
  colour constant text :=
       '\u231A-\u231B\u23E9-\u23EC\u23F0\u23F3\u25FD-\u25FE\u2614-\u2615'
    || '\u2648-\u2653\u267F\u2693\u26A1\u26AA-\u26AB\u26BD-\u26BE\u26C4-\u26C5\u26CE'
    || '\u26D4\u26EA\u26F2-\u26F3\u26F5\u26FA\u26FD\u2705\u270A-\u270B\u2728\u274C'
    || '\u274E\u2753-\u2755\u2757\u2795-\u2797\u27B0\u27BF\u2B1B-\u2B1C\u2B50\u2B55'
    || '\U0001F004\U0001F0CF\U0001F18E\U0001F191-\U0001F19A\U0001F201\U0001F21A'
    || '\U0001F22F\U0001F232-\U0001F236\U0001F238-\U0001F23A\U0001F250-\U0001F251'
    || '\U0001F300-\U0001F320\U0001F32D-\U0001F335\U0001F337-\U0001F37C'
    || '\U0001F37E-\U0001F393\U0001F3A0-\U0001F3CA\U0001F3CF-\U0001F3D3'
    || '\U0001F3E0-\U0001F3F0\U0001F3F4\U0001F3F8-\U0001F3FA\U0001F400-\U0001F43E'
    || '\U0001F440\U0001F442-\U0001F4FC\U0001F4FF-\U0001F53D\U0001F54B-\U0001F54E'
    || '\U0001F550-\U0001F567\U0001F57A\U0001F595-\U0001F596\U0001F5A4'
    || '\U0001F5FB-\U0001F64F\U0001F680-\U0001F6C5\U0001F6CC\U0001F6D0-\U0001F6D2'
    || '\U0001F6D5-\U0001F6DF\U0001F6EB-\U0001F6EC\U0001F6F4-\U0001F6FC'
    || '\U0001F7E0-\U0001F7F0\U0001F90C-\U0001F93A\U0001F93C-\U0001F945'
    || '\U0001F947-\U0001F9FF\U0001FA70-\U0001FAFF';
  -- plain symbols unless FE0F follows, like ❤ and ☀
  symbols constant text :=
       '\u00A9\u00AE\u203C\u2049\u2122\u2139\u2194-\u2199\u21A9-\u21AA\u2328\u23CF'
    || '\u23ED-\u23EF\u23F1-\u23F2\u23F8-\u23FA\u24C2\u25AA-\u25AB\u25B6\u25C0'
    || '\u25FB-\u25FC\u2600-\u2604\u260E\u2611\u2618\u261D\u2620\u2622-\u2623\u2626'
    || '\u262A\u262E-\u262F\u2638-\u263A\u2640\u2642\u265F-\u2660\u2663\u2665-\u2666'
    || '\u2668\u267B\u267E\u2692\u2694-\u2697\u2699\u269B-\u269C\u26A0\u26A7'
    || '\u26B0-\u26B1\u26C8\u26CF\u26D1\u26D3\u26E9\u26F0-\u26F1\u26F4\u26F7-\u26F9'
    || '\u2702\u2708-\u2709\u270C-\u270D\u270F\u2712\u2714\u2716\u271D\u2721'
    || '\u2733-\u2734\u2744\u2747\u2763-\u2764\u27A1\u2934-\u2935\u2B05-\u2B07\u3030'
    || '\u303D\u3297\u3299\U0001F170-\U0001F171\U0001F17E-\U0001F17F\U0001F202'
    || '\U0001F237\U0001F321\U0001F324-\U0001F32C\U0001F336\U0001F37D'
    || '\U0001F396-\U0001F397\U0001F399-\U0001F39B\U0001F39E-\U0001F39F'
    || '\U0001F3CB-\U0001F3CE\U0001F3D4-\U0001F3DF\U0001F3F3\U0001F3F5\U0001F3F7'
    || '\U0001F43F\U0001F441\U0001F4FD\U0001F549-\U0001F54A\U0001F56F-\U0001F570'
    || '\U0001F573-\U0001F579\U0001F587\U0001F58A-\U0001F58D\U0001F590\U0001F5A5'
    || '\U0001F5A8\U0001F5B1-\U0001F5B2\U0001F5BC\U0001F5C2-\U0001F5C4'
    || '\U0001F5D1-\U0001F5D3\U0001F5DC-\U0001F5DE\U0001F5E1\U0001F5E3\U0001F5E8'
    || '\U0001F5EF\U0001F5F3\U0001F5FA\U0001F6CB\U0001F6CD-\U0001F6CF'
    || '\U0001F6E0-\U0001F6E5\U0001F6E9\U0001F6F0\U0001F6F3';
  -- can have a skin tone
  people constant text :=
       '\u261D\u26F9\u270A-\u270D\U0001F385\U0001F3C2-\U0001F3C4\U0001F3C7'
    || '\U0001F3CA-\U0001F3CC\U0001F442-\U0001F443\U0001F446-\U0001F450'
    || '\U0001F466-\U0001F478\U0001F47C\U0001F481-\U0001F483\U0001F485-\U0001F487'
    || '\U0001F48F\U0001F491\U0001F4AA\U0001F574-\U0001F575\U0001F57A\U0001F590'
    || '\U0001F595-\U0001F596\U0001F645-\U0001F647\U0001F64B-\U0001F64F\U0001F6A3'
    || '\U0001F6B4-\U0001F6B6\U0001F6C0\U0001F6CC\U0001F90C\U0001F90F'
    || '\U0001F918-\U0001F91F\U0001F926\U0001F930-\U0001F939\U0001F93C-\U0001F93E'
    || '\U0001F977\U0001F9B5-\U0001F9B6\U0001F9B8-\U0001F9B9\U0001F9BB'
    || '\U0001F9CD-\U0001F9CF\U0001F9D1-\U0001F9DD\U0001FAC3-\U0001FAC5'
    || '\U0001FAF0-\U0001FAF8';
  tones constant text := '\U0001F3FB-\U0001F3FF';
  countries constant text :=
      'AC AD AE AF AG AI AL AM AO AQ AR AS AT AU AW AX AZ BA BB BD BE BF BG BH BI '
   || 'BJ BL BM BN BO BQ BR BS BT BV BW BY BZ CA CC CD CF CG CH CI CK CL CM CN CO '
   || 'CP CQ CR CU CV CW CX CY CZ DE DG DJ DK DM DO DZ EA EC EE EG EH ER ES ET EU '
   || 'FI FJ FK FM FO FR GA GB GD GE GF GG GH GI GL GM GN GP GQ GR GS GT GU GW GY '
   || 'HK HM HN HR HT HU IC ID IE IL IM IN IO IQ IR IS IT JE JM JO JP KE KG KH KI '
   || 'KM KN KP KR KW KY KZ LA LB LC LI LK LR LS LT LU LV LY MA MC MD ME MF MG MH '
   || 'MK ML MM MN MO MP MQ MR MS MT MU MV MW MX MY MZ NA NC NE NF NG NI NL NO NP '
   || 'NR NU NZ OM PA PE PF PG PH PK PL PM PN PR PS PT PW PY QA RE RO RS RU RW SA '
   || 'SB SC SD SE SG SH SI SJ SK SL SM SN SO SR SS ST SV SX SY SZ TA TC TD TF TG '
   || 'TH TJ TK TL TM TN TO TR TT TV TW TZ UA UG UM UN US UY UZ VA VC VE VG VI VN '
   || 'VU WF WS XK YE YT ZA ZM ZW ';
  joined text;   -- t without FE0F, and with + where the pieces are joined
  bare   text;   -- the same, without skin tones
begin
  -- the longest real one (a couple kissing, two skin tones) is 10 characters
  if t is null or char_length(t) not between 1 and 10 then
    return false;
  end if;

  -- FLAGS of countries: two special letters that must be a real country code
  if t ~ '^[🇦-🇿][🇦-🇿]$' then
    return strpos(countries,
                  translate(t, '🇦🇧🇨🇩🇪🇫🇬🇭🇮🇯🇰🇱🇲🇳🇴🇵🇶🇷🇸🇹🇺🇻🇼🇽🇾🇿',
                               'ABCDEFGHIJKLMNOPQRSTUVWXYZ') || ' ') > 0;
  end if;

  -- England, Scotland and Wales are built differently: 🏴 + hidden letters
  if t in ('🏴󠁧󠁢󠁥󠁮󠁧󠁿', '🏴󠁧󠁢󠁳󠁣󠁴󠁿', '🏴󠁧󠁢󠁷󠁬󠁳󠁿') then
    return true;
  end if;

  -- KEYCAPS like 1️⃣. A plain 1 doesn't match: it needs the box around it.
  if t ~ '^[0-9#*]\uFE0F?\u20E3$' then
    return true;
  end if;

  -- From here on: pieces, each with at most one FE0F or skin tone behind it...
  if t !~ ('^[^\u200D\uFE0F' || tones || '][\uFE0F' || tones || ']?'
        || '(\u200D[^\u200D\uFE0F' || tones || '][\uFE0F' || tones || ']?)*$') then
    return false;
  end if;
  -- ...and a skin tone only on something that has skin.
  if t ~ ('[^' || people || '][' || tones || ']') then
    return false;
  end if;

  joined := replace(replace(t, U&'\FE0F', ''), U&'\200D', '+');
  bare   := regexp_replace(joined, '[' || tones || ']', '', 'g');

  -- ONE PIECE
  if char_length(bare) = 1 then
    return bare ~ ('[' || colour || ']')
        or (bare ~ ('[' || symbols || ']') and char_length(t) = 2);
  end if;

  -- SEVERAL PIECES JOINED. Only the combinations that exist as one emoji:
  -- joining 🔥 to 💩 still shows two, so that is refused.
  return
    -- people with a job, a hair style, or a wheelchair or cane
       bare ~ '^[👨👩🧑]\+([⚕⚖✈🌾🍳🍼🎓🎤🎨🏫🏭💻💼🔧🔬🚀🚒🦰🦱🦲🦳]|[🦯🦼🦽](\+➡)?)$'
    -- people doing something, as a woman or a man, and facing right
    or bare ~ '^[⛹🏃🏄🏊🏋🏌👮👯👰👱👳👷💁💂💆💇🕵🙅🙆🙇🙋🙍🙎🚣🚴🚵🚶🤦🤵🤷🤸🤹🤼🤽🤾🦸🦹🧍🧎🧏🧔🧖🧗🧘🧙🧚🧛🧜🧝🧞🧟]\+[♀♂]$'
    or bare ~ '^[🏃🚶🧎](\+[♀♂])?\+➡$'
    -- families (these never have skin tones, so this looks at `joined`)
    or joined ~ '^(👨|👩|👨\+👩|👨\+👨|👩\+👩)\+(👦|👧|👧\+👦|👦\+👦|👧\+👧)$'
    or joined ~ '^🧑(\+🧑)?\+🧒(\+🧒)?$'
    -- two people: in love, kissing, holding hands, dancing, wrestling
    or bare ~ '^(👩\+(❤|❤\+💋|🤝)\+👨|👨\+(❤|❤\+💋|🤝|🐰|🫯)\+👨|👩\+(❤|❤\+💋|🤝|🐰|🫯)\+👩|🧑\+(❤|❤\+💋|🤝|🐰|🫯)\+🧑)$'
    -- the rest
    or bare = any (array[
         '🫱+🫲', '🧑+🎄', '🧑+🩰', '❤+🔥', '❤+🩹', '🏳+🌈', '🏳+⚧', '🏴+☠',
         '🐈+⬛', '🐦+⬛', '🐦+🔥', '🐻+❄', '🐕+🦺', '👁+🗨', '⛓+💥', '🍄+🟫',
         '🍋+🟩', '😮+💨', '😵+💫', '😶+🌫', '🙂+↔', '🙂+↕']);
end;
$$;

-- The check below runs as the person who is reacting, so they need this.
revoke all on function public.is_one_emoji(text) from public, anon;
grant execute on function public.is_one_emoji(text) to authenticated, service_role;

alter table public.reactions
  drop constraint if exists reactions_type_check;
alter table public.reactions
  add  constraint reactions_type_check
  check (type in ('fire', 'heart', 'sleepy', 'poop') or public.is_one_emoji(type));
