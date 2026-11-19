/**
 * Local demo data on top of `npm run seed`: a fuller menu (pastries, food, cold
 * drinks), coffee detail on the existing drinks, a photo for every item, and a
 * few weeks of tickets that include the new items so Analytics shows them.
 *
 * Run it after the base seed:  npm run seed && npm run seed:demo
 *
 * Safe to run again: items are upserted by id, photos already on disk are not
 * fetched twice, and the extra tickets are only added once. Photos come from
 * Wikimedia Commons (licences listed in PHOTOS) and are saved under
 * server/uploads, which is not committed.
 */
import fs from 'node:fs';
import path from 'node:path';
import mongoose from 'mongoose';
import { connectDb } from '../config/db.js';
import { MenuItem } from '../models/MenuItem.js';
import { Customer } from '../models/Customer.js';
import { movePoints, SYSTEM } from '../lib/points.js';
import { Order } from '../models/Order.js';
import { ORDER_ID_BASE, pointsForTotal } from '../config/orders.js';
import { UPLOAD_DIR, UPLOAD_ROUTE } from '../lib/upload.js';

/** [thumbnail URL, Commons file name, licence]. */
const PHOTOS: Record<string, [string, string, string]> = {
  espresso: ['https://thumb.wikimedia.org/wikipedia/commons/thumb/d/d5/Gray_espresso_cup_with_amaretto.jpg/960px-Gray_espresso_cup_with_amaretto.jpg', 'Gray espresso cup with amaretto.jpg', 'CC BY-SA 4.0'],
  ristretto: ['https://thumb.wikimedia.org/wikipedia/commons/thumb/4/41/Espresso_BW_1.jpg/960px-Espresso_BW_1.jpg', 'Espresso BW 1.jpg', 'Public domain'],
  cortado: ['https://thumb.wikimedia.org/wikipedia/commons/thumb/2/24/Cafe_Cortado_-_Luis_Tamayo.jpg/960px-Cafe_Cortado_-_Luis_Tamayo.jpg', 'Cafe Cortado - Luis Tamayo.jpg', 'CC BY-SA 2.0'],
  americano: ['https://thumb.wikimedia.org/wikipedia/commons/thumb/7/70/Cinnamon_Bun_and_Americano_-_M%26S_Caf%C3%A9%2C_Worthing_2026-11-02.jpg/960px-Cinnamon_Bun_and_Americano_-_M%26S_Caf%C3%A9%2C_Worthing_2026-11-02.jpg', 'Cinnamon Bun and Americano - M&S Café, Worthing 2026-11-02.jpg', 'CC0'],
  cappuccino: ['https://thumb.wikimedia.org/wikipedia/commons/thumb/3/34/Cappuccino_and_cookie.jpg/960px-Cappuccino_and_cookie.jpg', 'Cappuccino and cookie.jpg', 'CC BY-SA 4.0'],
  latte: ['https://thumb.wikimedia.org/wikipedia/commons/thumb/0/06/Latte_art.jpg/960px-Latte_art.jpg', 'Latte art.jpg', 'CC BY-SA 2.0'],
  flatwhite: ['https://thumb.wikimedia.org/wikipedia/commons/thumb/3/3c/Flat_white_coffee_at_Highdown_Gardens%2C_Worthing%2C_West_Sussex%2C_England.jpg/960px-Flat_white_coffee_at_Highdown_Gardens%2C_Worthing%2C_West_Sussex%2C_England.jpg', 'Flat white coffee at Highdown Gardens, Worthing, West Sussex, England.jpg', 'CC BY-SA 4.0'],
  cocoa: ['https://thumb.wikimedia.org/wikipedia/commons/thumb/3/34/2014-06-30_Dr_Durham_special_latte_at_Cocoa_Cinnamon.jpg/960px-2014-06-30_Dr_Durham_special_latte_at_Cocoa_Cinnamon.jpg', '2014-06-30 Dr Durham special latte at Cocoa Cinnamon.jpg', 'CC BY-SA 3.0'],
  hotchoc: ['https://thumb.wikimedia.org/wikipedia/commons/thumb/a/a2/Hot_chocolate_%282%29.jpg/960px-Hot_chocolate_%282%29.jpg', 'Hot chocolate (2).jpg', 'CC BY 2.0'],
  batch: ['https://thumb.wikimedia.org/wikipedia/commons/thumb/4/4d/Caf%C3%A9_coado.jpg/960px-Caf%C3%A9_coado.jpg', 'Café coado.jpg', 'CC BY-SA 4.0'],
  raf: ['https://upload.wikimedia.org/wikipedia/commons/1/1a/Rafcoffe.jpg', 'Rafcoffe.jpg', 'CC BY-SA 4.0'],
  pistachio: ['https://thumb.wikimedia.org/wikipedia/commons/thumb/e/eb/Pistachios_gelato_Milkshakes_-_domed_plastic_cup.jpg/960px-Pistachios_gelato_Milkshakes_-_domed_plastic_cup.jpg', 'Pistachios gelato Milkshakes - domed plastic cup.jpg', 'CC BY 2.0'],
  rafhalva: ['https://upload.wikimedia.org/wikipedia/commons/e/e0/Caff%C3%A8_Mocha_by_Phil.jpg', 'Caffè Mocha by Phil.jpg', 'CC BY 3.0'],
  mocha: ['https://thumb.wikimedia.org/wikipedia/commons/thumb/3/3c/Gingerbread_mocha_-_T_%40_The_Dials_2024-01-06.jpg/960px-Gingerbread_mocha_-_T_%40_The_Dials_2024-01-06.jpg', 'Gingerbread mocha - T @ The Dials 2024-01-06.jpg', 'CC0'],
  matcha: ['https://thumb.wikimedia.org/wikipedia/commons/thumb/1/1f/Matcha_tea_latte_with_rosetta_latte_art.jpg/960px-Matcha_tea_latte_with_rosetta_latte_art.jpg', 'Matcha tea latte with rosetta latte art.jpg', 'CC BY-SA 4.0'],
  icedlatte: ['https://thumb.wikimedia.org/wikipedia/commons/thumb/f/f2/Iced_latte_-_Trading_Post_Coffee_Roasters_2024-06-21.jpg/960px-Iced_latte_-_Trading_Post_Coffee_Roasters_2024-06-21.jpg', 'Iced latte - Trading Post Coffee Roasters 2024-06-21.jpg', 'CC0'],
  coldbrew: ['https://thumb.wikimedia.org/wikipedia/commons/thumb/d/d2/Maple_Cream_Cold_Brew_-_Trading_Post_Coffee_Roasters_2026-07-16.jpg/960px-Maple_Cream_Cold_Brew_-_Trading_Post_Coffee_Roasters_2026-07-16.jpg', 'Maple Cream Cold Brew - Trading Post Coffee Roasters 2026-07-16.jpg', 'CC0'],
  blacktea: ['https://thumb.wikimedia.org/wikipedia/commons/thumb/2/28/A_cup_of_black_tea_from_Srimangal_Bangladesh.jpg/960px-A_cup_of_black_tea_from_Srimangal_Bangladesh.jpg', 'A cup of black tea from Srimangal Bangladesh.jpg', 'CC BY-SA 4.0'],
  lemontea: ['https://thumb.wikimedia.org/wikipedia/commons/thumb/8/8a/Hot_Lemon_1.jpg/960px-Hot_Lemon_1.jpg', 'Hot Lemon 1.jpg', 'CC BY-SA 4.0'],
  hibiscus: ['https://upload.wikimedia.org/wikipedia/commons/3/3c/Hibiscus_tea.jpg', 'Hibiscus tea.jpg', 'CC BY-SA 4.0'],
  ginger: ['https://thumb.wikimedia.org/wikipedia/commons/thumb/0/06/A_Cup_Of_Ginger_Tea.jpg/960px-A_Cup_Of_Ginger_Tea.jpg', 'A Cup Of Ginger Tea.jpg', 'CC0'],
  thyme: ['https://thumb.wikimedia.org/wikipedia/commons/thumb/f/f2/Seombaengnihyang-cha.jpg/960px-Seombaengnihyang-cha.jpg', 'Seombaengnihyang-cha.jpg', 'CC BY 2.0'],
  berrytea: ['https://thumb.wikimedia.org/wikipedia/commons/thumb/a/af/Raspberry_tea_with_honey_in_Poznan.jpg/960px-Raspberry_tea_with_honey_in_Poznan.jpg', 'Raspberry tea with honey in Poznan.jpg', 'CC BY-SA 4.0'],
  mango: ['https://thumb.wikimedia.org/wikipedia/commons/thumb/7/7e/Fruit_tea_%28hot%29.jpg/960px-Fruit_tea_%28hot%29.jpg', 'Fruit tea (hot).jpg', 'CC BY-SA 3.0'],
  seabuckthorn: ['https://upload.wikimedia.org/wikipedia/commons/f/f3/Glass_of_iced_tea_-_Evan_Swigart.jpg', 'Glass of iced tea - Evan Swigart.jpg', 'CC BY 2.0'],
  cranberry: ['https://thumb.wikimedia.org/wikipedia/commons/thumb/8/86/Cocktail_beverage_juice_%28Unsplash%29.jpg/960px-Cocktail_beverage_juice_%28Unsplash%29.jpg', 'Cocktail beverage juice (Unsplash).jpg', 'CC0'],
  mulled: ['https://thumb.wikimedia.org/wikipedia/commons/thumb/f/fc/Gl%C3%BChwein_%28hot_mulled_wine%29_in_a_glass_with_an_orange_slice_07.jpg/960px-Gl%C3%BChwein_%28hot_mulled_wine%29_in_a_glass_with_an_orange_slice_07.jpg', 'Glühwein (hot mulled wine) in a glass with an orange slice 07.jpg', 'CC BY 2.0'],
  croissant: ['https://thumb.wikimedia.org/wikipedia/commons/thumb/a/a6/Croissant_3.jpg/960px-Croissant_3.jpg', 'Croissant 3.jpg', 'CC BY-SA 4.0'],
  almondcroissant: ['https://thumb.wikimedia.org/wikipedia/commons/thumb/c/cf/Chocolate_%26_almond_croissant_-_GAIL%27s_2024-07-14.jpg/960px-Chocolate_%26_almond_croissant_-_GAIL%27s_2024-07-14.jpg', "Chocolate & almond croissant - GAIL's 2024-07-14.jpg", 'CC0'],
  cinnamon: ['https://thumb.wikimedia.org/wikipedia/commons/thumb/c/c5/Rollo_de_canela_%28Cinnamon_roll%29.jpg/960px-Rollo_de_canela_%28Cinnamon_roll%29.jpg', 'Rollo de canela (Cinnamon roll).jpg', 'CC BY-SA 3.0'],
  cheesecake: ['https://thumb.wikimedia.org/wikipedia/commons/thumb/0/09/New_York_cheesecake_2.jpg/960px-New_York_cheesecake_2.jpg', 'New York cheesecake 2.jpg', 'CC BY-SA 4.0'],
  medovik: ['https://upload.wikimedia.org/wikipedia/commons/2/23/Honey_cake_Medovik.jpg', 'Honey cake Medovik.jpg', 'CC BY 2.0'],
  muffin: ['https://thumb.wikimedia.org/wikipedia/commons/thumb/8/8a/Muffin_NIH.jpg/960px-Muffin_NIH.jpg', 'Muffin NIH.jpg', 'Public domain'],
  tiramisu: ['https://thumb.wikimedia.org/wikipedia/commons/thumb/e/e7/Classic_Italian_Tiramisu-3_%2829989504485%29.jpg/960px-Classic_Italian_Tiramisu-3_%2829989504485%29.jpg', 'Classic Italian Tiramisu-3 (29989504485).jpg', 'CC BY 2.0'],
  brownie: ['https://thumb.wikimedia.org/wikipedia/commons/thumb/3/35/Chocolate_brownies.jpg/960px-Chocolate_brownies.jpg', 'Chocolate brownies.jpg', 'CC BY-SA 3.0'],
  chickensandwich: ['https://thumb.wikimedia.org/wikipedia/commons/thumb/0/0a/Chicken_sandwich.jpg/960px-Chicken_sandwich.jpg', 'Chicken sandwich.jpg', 'CC BY-SA 3.0'],
  club: ['https://thumb.wikimedia.org/wikipedia/commons/thumb/9/98/Club_sandwiches_in_hong_kong.jpg/960px-Club_sandwiches_in_hong_kong.jpg', 'Club sandwiches in hong kong.jpg', 'CC BY-SA 4.0'],
  avocado: ['https://thumb.wikimedia.org/wikipedia/commons/thumb/e/e4/Smashed_Avocado_on_Sourdough_Toast_with_Chai_Latte_-_M%26S_cafe_2023-08-08.jpg/960px-Smashed_Avocado_on_Sourdough_Toast_with_Chai_Latte_-_M%26S_cafe_2023-08-08.jpg', 'Smashed Avocado on Sourdough Toast with Chai Latte - M&S cafe 2023-08-08.jpg', 'CC0'],
  syrniki: ['https://thumb.wikimedia.org/wikipedia/commons/thumb/7/7e/Syrniki6.jpg/960px-Syrniki6.jpg', 'Syrniki6.jpg', 'CC BY-SA 3.0'],
  omelette: ['https://thumb.wikimedia.org/wikipedia/commons/thumb/b/b1/FoodOmelete.jpg/960px-FoodOmelete.jpg', 'FoodOmelete.jpg', 'Public domain'],
  samsa: ['https://thumb.wikimedia.org/wikipedia/commons/thumb/0/09/Uyghur_samsa.jpg/960px-Uyghur_samsa.jpg', 'Uyghur samsa.jpg', 'CC BY-SA 3.0'],
  oj: ['https://thumb.wikimedia.org/wikipedia/commons/thumb/6/67/Orange_juice_1_edit1.jpg/960px-Orange_juice_1_edit1.jpg', 'Orange juice 1 edit1.jpg', 'Public domain'],
  lemonade: ['https://thumb.wikimedia.org/wikipedia/commons/thumb/6/6e/Homemade_Mint_Lemonade%2CBangladesh.jpg/960px-Homemade_Mint_Lemonade%2CBangladesh.jpg', 'Homemade Mint Lemonade,Bangladesh.jpg', 'CC BY-SA 4.0'],
  water: ['https://thumb.wikimedia.org/wikipedia/commons/thumb/e/e5/Fasting_4-Fasting-a-glass-of-water-on-an-empty-plate.jpg/960px-Fasting_4-Fasting-a-glass-of-water-on-an-empty-plate.jpg', 'Fasting 4-Fasting-a-glass-of-water-on-an-empty-plate.jpg', 'CC BY-SA 3.0'],
};

type Ingredient = { name: string; amount: string };
type Detail = {
  photo: keyof typeof PHOTOS;
  description: string;
  roast?: 'Light' | 'Medium' | 'Dark';
  origin?: string;
  caffeineMg?: number;
  calories?: number;
  prepMinutes?: number;
  ingredients?: Ingredient[];
};

const ing = (...pairs: [string, string][]): Ingredient[] => pairs.map(([name, amount]) => ({ name, amount }));
const ETHIOPIA_BRAZIL = 'Эфиопия / Бразилия';

/** Detail for the drinks the base seed creates, keyed by name without the size. */
const EXISTING: Record<string, Detail> = {
  'Эспрессо': { photo: 'espresso', description: 'Плотный двойной шот с карамельной сладостью и долгим послевкусием.', roast: 'Medium', origin: ETHIOPIA_BRAZIL, caffeineMg: 125, calories: 5, prepMinutes: 1, ingredients: ing(['Эспрессо', '2 шота']) },
  'Ристретто': { photo: 'ristretto', description: 'Короткий, концентрированный эспрессо — меньше воды, больше вкуса.', roast: 'Dark', origin: 'Бразилия', caffeineMg: 100, calories: 3, prepMinutes: 1, ingredients: ing(['Эспрессо', '20 мл']) },
  'Кортадо': { photo: 'cortado', description: 'Эспрессо и равное количество тёплого молока.', roast: 'Medium', origin: ETHIOPIA_BRAZIL, caffeineMg: 125, calories: 60, prepMinutes: 2, ingredients: ing(['Эспрессо', '2 шота'], ['Молоко', '60 мл']) },
  'Американо': { photo: 'americano', description: 'Эспрессо, разбавленный горячей водой. Чистый вкус зерна.', roast: 'Medium', origin: ETHIOPIA_BRAZIL, caffeineMg: 150, calories: 10, prepMinutes: 2, ingredients: ing(['Эспрессо', '2 шота'], ['Горячая вода', '200 мл']) },
  'Копучино': { photo: 'cappuccino', description: 'Классика: эспрессо, молоко и плотная бархатная пена.', roast: 'Medium', origin: ETHIOPIA_BRAZIL, caffeineMg: 125, calories: 130, prepMinutes: 3, ingredients: ing(['Эспрессо', '2 шота'], ['Молоко', '180 мл']) },
  'Латте': { photo: 'latte', description: 'Мягкий кофе с большим количеством молока и тонкой пенкой.', roast: 'Medium', origin: ETHIOPIA_BRAZIL, caffeineMg: 125, calories: 180, prepMinutes: 3, ingredients: ing(['Эспрессо', '2 шота'], ['Молоко', '250 мл']) },
  'Флет Уайт': { photo: 'flatwhite', description: 'Двойной ристретто и шелковистое молоко — кофейнее латте.', roast: 'Medium', origin: 'Колумбия', caffeineMg: 130, calories: 110, prepMinutes: 3, ingredients: ing(['Ристретто', '2 шота'], ['Молоко', '150 мл']) },
  'Какао': { photo: 'cocoa', description: 'Натуральное какао на молоке с лёгкой ноткой корицы.', calories: 220, prepMinutes: 3, ingredients: ing(['Какао-порошок', '2 ст. л.'], ['Молоко', '250 мл'], ['Сахар', 'по вкусу']) },
  'Горячий Шоколад': { photo: 'hotchoc', description: 'Густой бельгийский шоколад со взбитыми сливками.', calories: 340, prepMinutes: 4, ingredients: ing(['Тёмный шоколад', '50 г'], ['Молоко', '200 мл'], ['Сливки', '30 мл']) },
  'Батч Брю (Филтр)': { photo: 'batch', description: 'Фильтр-кофе светлой обжарки: ягодная кислотность и чайное тело.', roast: 'Light', origin: 'Эфиопия, Иргачефф', caffeineMg: 170, calories: 5, prepMinutes: 1, ingredients: ing(['Фильтр-кофе', '250 мл']) },
  'Раф (классик)': { photo: 'raf', description: 'Эспрессо, взбитый со сливками и ванильным сахаром.', roast: 'Medium', origin: ETHIOPIA_BRAZIL, caffeineMg: 80, calories: 290, prepMinutes: 4, ingredients: ing(['Эспрессо', '1 шот'], ['Сливки 10%', '200 мл'], ['Ванильный сахар', '10 г']) },
  'Раф фисташковый': { photo: 'pistachio', description: 'Раф с фисташковой пастой — сливочный и ореховый.', roast: 'Medium', origin: ETHIOPIA_BRAZIL, caffeineMg: 80, calories: 330, prepMinutes: 4, ingredients: ing(['Эспрессо', '1 шот'], ['Сливки 10%', '200 мл'], ['Фисташковая паста', '20 г']) },
  'Раф с халвой': { photo: 'rafhalva', description: 'Восточная версия рафа с кунжутной халвой.', roast: 'Medium', origin: ETHIOPIA_BRAZIL, caffeineMg: 80, calories: 350, prepMinutes: 4, ingredients: ing(['Эспрессо', '1 шот'], ['Сливки 10%', '200 мл'], ['Халва', '25 г']) },
  'Мокачино': { photo: 'mocha', description: 'Эспрессо, шоколад и молоко под шапкой пены.', roast: 'Dark', origin: 'Бразилия', caffeineMg: 125, calories: 260, prepMinutes: 3, ingredients: ing(['Эспрессо', '2 шота'], ['Шоколадный соус', '30 мл'], ['Молоко', '200 мл']) },
  'Матча латте': { photo: 'matcha', description: 'Японский чай матча, взбитый с молоком. Мягкая бодрость без горечи.', origin: 'Япония, Удзи', caffeineMg: 70, calories: 160, prepMinutes: 3, ingredients: ing(['Матча', '2 г'], ['Молоко', '250 мл']) },
  'Черный-зеленый': { photo: 'blacktea', description: 'Листовой чёрный или зелёный чай на выбор, в чайнике.', caffeineMg: 40, calories: 0, prepMinutes: 3, ingredients: ing(['Листовой чай', '5 г'], ['Вода', '400 мл']) },
  'С лимоном': { photo: 'lemontea', description: 'Чёрный чай с долькой лимона и мёдом по желанию.', caffeineMg: 40, calories: 25, prepMinutes: 3, ingredients: ing(['Чёрный чай', '5 г'], ['Лимон', '2 дольки']) },
  'Брусника Каркаде': { photo: 'hibiscus', description: 'Кисло-сладкий каркаде с брусникой. Хорош и горячим, и со льдом.', calories: 70, prepMinutes: 4, ingredients: ing(['Каркаде', '5 г'], ['Брусника', '40 г'], ['Сироп', '15 мл']) },
  'Имбир лимон': { photo: 'ginger', description: 'Свежий имбирь, лимон и мёд — согревает в холодный день.', calories: 80, prepMinutes: 4, ingredients: ing(['Имбирь', '20 г'], ['Лимон', '½ шт.'], ['Мёд', '20 г']) },
  'Смородина Чабрец': { photo: 'thyme', description: 'Чёрная смородина с веточками чабреца.', calories: 75, prepMinutes: 4, ingredients: ing(['Смородина', '50 г'], ['Чабрец', '2 веточки'], ['Сироп', '15 мл']) },
  'Смородина малина': { photo: 'berrytea', description: 'Ягодный чай из смородины и малины.', calories: 85, prepMinutes: 4, ingredients: ing(['Смородина', '30 г'], ['Малина', '30 г'], ['Чёрный чай', '3 г']) },
  'Манго маракуя': { photo: 'mango', description: 'Тропический фруктовый чай с пюре манго и маракуйи.', calories: 95, prepMinutes: 4, ingredients: ing(['Пюре манго', '40 г'], ['Маракуйя', '20 г'], ['Зелёный чай', '3 г']) },
  'Облепиха апельсин': { photo: 'seabuckthorn', description: 'Облепиха с апельсином — яркий, чуть терпкий.', calories: 90, prepMinutes: 4, ingredients: ing(['Облепиха', '50 г'], ['Апельсин', '2 дольки'], ['Мёд', '15 г']) },
  'Клюква апельсин': { photo: 'cranberry', description: 'Клюква и апельсин: кислинка и цитрусовая свежесть.', calories: 85, prepMinutes: 4, ingredients: ing(['Клюква', '40 г'], ['Апельсин', '2 дольки'], ['Сироп', '15 мл']) },
  'Глитвейн': { photo: 'mulled', description: 'Безалкогольный глинтвейн на виноградном соке со специями.', calories: 140, prepMinutes: 5, ingredients: ing(['Виноградный сок', '250 мл'], ['Корица, гвоздика, бадьян', 'щепотка'], ['Апельсин', '1 долька']) },
};

type NewItem = Detail & { id: string; name: string; category: 'Coffee' | 'Pastry' | 'Food' | 'Other'; price: number };

/** Items the base seed does not have. Ids start with `demo-`. */
const NEW_ITEMS: NewItem[] = [
  { id: 'demo-iced-latte', name: 'Айс латте', category: 'Coffee', price: 30000, photo: 'icedlatte', description: 'Эспрессо и холодное молоко со льдом.', roast: 'Medium', origin: ETHIOPIA_BRAZIL, caffeineMg: 125, calories: 150, prepMinutes: 2, ingredients: ing(['Эспрессо', '2 шота'], ['Молоко', '200 мл'], ['Лёд', '150 г']) },
  { id: 'demo-cold-brew', name: 'Колд брю', category: 'Coffee', price: 32000, photo: 'coldbrew', description: 'Кофе холодного заваривания — 16 часов настаивания, мягкий и сладковатый.', roast: 'Light', origin: 'Колумбия', caffeineMg: 200, calories: 5, prepMinutes: 1, ingredients: ing(['Колд брю', '300 мл'], ['Лёд', '100 г']) },

  { id: 'demo-croissant', name: 'Круассан', category: 'Pastry', price: 18000, photo: 'croissant', description: 'Слоёный круассан на сливочном масле, выпекаем каждое утро.', calories: 270, prepMinutes: 1, ingredients: ing(['Слоёное тесто', '80 г'], ['Сливочное масло', '25 г']) },
  { id: 'demo-almond-croissant', name: 'Круассан миндальный', category: 'Pastry', price: 25000, photo: 'almondcroissant', description: 'С миндальным кремом и лепестками миндаля.', calories: 420, prepMinutes: 1, ingredients: ing(['Круассан', '1 шт.'], ['Миндальный крем', '40 г'], ['Миндальные лепестки', '10 г']) },
  { id: 'demo-cinnamon-roll', name: 'Синнабон', category: 'Pastry', price: 28000, photo: 'cinnamon', description: 'Булочка с корицей и сливочно-сырной глазурью.', calories: 450, prepMinutes: 2, ingredients: ing(['Сдобное тесто', '100 г'], ['Корица', '5 г'], ['Глазурь', '30 г']) },
  { id: 'demo-cheesecake', name: 'Чизкейк Нью-Йорк', category: 'Pastry', price: 32000, photo: 'cheesecake', description: 'Классический запечённый чизкейк с ягодным соусом.', calories: 400, prepMinutes: 1, ingredients: ing(['Сливочный сыр', '120 г'], ['Песочная основа', '30 г'], ['Ягодный соус', '20 г']) },
  { id: 'demo-medovik', name: 'Медовик', category: 'Pastry', price: 28000, photo: 'medovik', description: 'Тонкие медовые коржи со сметанным кремом.', calories: 380, prepMinutes: 1, ingredients: ing(['Медовые коржи', '6 слоёв'], ['Сметанный крем', '60 г']) },
  { id: 'demo-muffin', name: 'Маффин черничный', category: 'Pastry', price: 18000, photo: 'muffin', description: 'Влажный маффин с целыми ягодами черники.', calories: 340, prepMinutes: 1, ingredients: ing(['Тесто', '90 г'], ['Черника', '25 г']) },
  { id: 'demo-tiramisu', name: 'Тирамису', category: 'Pastry', price: 35000, photo: 'tiramisu', description: 'Савоярди, пропитанные эспрессо, и крем маскарпоне.', calories: 450, prepMinutes: 1, ingredients: ing(['Маскарпоне', '80 г'], ['Савоярди', '3 шт.'], ['Эспрессо', '30 мл'], ['Какао', 'щепотка']) },
  { id: 'demo-brownie', name: 'Брауни', category: 'Pastry', price: 20000, photo: 'brownie', description: 'Шоколадный брауни с влажной серединкой.', calories: 370, prepMinutes: 1, ingredients: ing(['Тёмный шоколад', '40 г'], ['Сливочное масло', '20 г'], ['Грецкий орех', '10 г']) },

  { id: 'demo-chicken-sandwich', name: 'Сэндвич с курицей', category: 'Food', price: 35000, photo: 'chickensandwich', description: 'Поджаренный хлеб, куриная грудка, сыр и свежие овощи.', calories: 480, prepMinutes: 5, ingredients: ing(['Хлеб', '2 ломтика'], ['Куриная грудка', '100 г'], ['Сыр', '30 г'], ['Томат, салат', '40 г']) },
  { id: 'demo-club-sandwich', name: 'Клаб-сэндвич', category: 'Food', price: 38000, photo: 'club', description: 'Трёхслойный сэндвич с индейкой, яйцом и овощами.', calories: 560, prepMinutes: 6, ingredients: ing(['Хлеб', '3 ломтика'], ['Индейка', '80 г'], ['Яйцо', '1 шт.'], ['Овощи', '50 г']) },
  { id: 'demo-avocado-toast', name: 'Авокадо-тост', category: 'Food', price: 40000, photo: 'avocado', description: 'Хлеб на закваске, авокадо, черри и микрозелень.', calories: 390, prepMinutes: 5, ingredients: ing(['Хлеб на закваске', '1 ломоть'], ['Авокадо', '½ шт.'], ['Черри', '4 шт.']) },
  { id: 'demo-syrniki', name: 'Сырники', category: 'Food', price: 32000, photo: 'syrniki', description: 'Три сырника со сметаной и ягодным джемом.', calories: 450, prepMinutes: 8, ingredients: ing(['Творог', '180 г'], ['Сметана', '40 г'], ['Джем', '30 г']) },
  { id: 'demo-omelette', name: 'Омлет', category: 'Food', price: 30000, photo: 'omelette', description: 'Нежный омлет из трёх яиц с сыром и зеленью.', calories: 350, prepMinutes: 7, ingredients: ing(['Яйца', '3 шт.'], ['Сыр', '30 г'], ['Зелень', 'по вкусу']) },
  { id: 'demo-samsa', name: 'Самса', category: 'Food', price: 12000, photo: 'samsa', description: 'Слоёная самса с говядиной и луком, из тандыра.', calories: 330, prepMinutes: 1, ingredients: ing(['Слоёное тесто', '90 г'], ['Говядина', '60 г'], ['Лук', '20 г']) },

  { id: 'demo-orange-juice', name: 'Апельсиновый фреш', category: 'Other', price: 30000, photo: 'oj', description: 'Свежевыжатый сок из апельсинов.', calories: 120, prepMinutes: 3, ingredients: ing(['Апельсины', '3 шт.']) },
  { id: 'demo-lemonade', name: 'Лимонад мята-лайм', category: 'Other', price: 25000, photo: 'lemonade', description: 'Домашний лимонад с лаймом и свежей мятой.', calories: 110, prepMinutes: 2, ingredients: ing(['Лайм', '1 шт.'], ['Мята', '5 листьев'], ['Содовая', '250 мл']) },
  { id: 'demo-water', name: 'Вода', category: 'Other', price: 8000, photo: 'water', description: 'Негазированная питьевая вода, 0,5 л.', calories: 0, prepMinutes: 0, ingredients: [] },
];

const DEMO_PHOTO_PREFIX = 'demo-';

async function download(url: string): Promise<Buffer> {
  let lastErr: unknown;
  for (let attempt = 0; attempt < 4; attempt += 1) {
    try {
      const res = await fetch(url, { headers: { 'User-Agent': 'robusta-demo-seed/1.0' } });
      if (res.ok) return Buffer.from(await res.arrayBuffer());
      lastErr = new Error(`HTTP ${res.status}`);
      if (res.status !== 429 && res.status < 500) break;
    } catch (err) {
      lastErr = err;
    }
    await new Promise((r) => setTimeout(r, 3000 * (attempt + 1)));
  }
  throw lastErr;
}

/** Downloads each photo once into a cache file, then copies it per item. */
async function photoFor(itemId: string, key: string): Promise<string> {
  const cache = path.join(UPLOAD_DIR, `${DEMO_PHOTO_PREFIX}src-${key}.jpg`);
  if (!fs.existsSync(cache)) {
    fs.writeFileSync(cache, await download(PHOTOS[key][0]));
    await new Promise((r) => setTimeout(r, 400)); // be polite to Commons
  }
  // One file per item: deleting one item's image from the Menu screen removes
  // its file, so sized variants must not share one.
  const name = `${DEMO_PHOTO_PREFIX}${itemId}.jpg`;
  fs.copyFileSync(cache, path.join(UPLOAD_DIR, name));
  return `${UPLOAD_ROUTE}/${name}`;
}

function detailFields(d: Detail) {
  return {
    description: d.description,
    roast: d.roast ?? '',
    origin: d.origin ?? '',
    caffeineMg: d.caffeineMg,
    calories: d.calories,
    prepMinutes: d.prepMinutes,
    ingredients: d.ingredients ?? [],
  };
}

function pick<T>(arr: readonly T[]): T {
  return arr[Math.floor(Math.random() * arr.length)];
}

/** ~45 days of tickets mixing a drink with food, so the new items have sales. */
async function addDemoOrders() {
  if (await Order.exists({ 'lines.menuItemId': /^demo-/ })) {
    console.log('[demo] tickets with demo items already exist — skipping');
    return;
  }

  const items = await MenuItem.find({ archived: { $ne: true } }).lean();
  const drinks = items.filter((i) => i.category === 'Coffee' || i.category === 'Tea');
  const extras = items.filter((i) => i.id.startsWith('demo-') && i.category !== 'Coffee');
  const customers = await Customer.find().lean();
  if (!drinks.length || !extras.length || !customers.length) return;

  const last = await Order.find().sort({ placedAt: -1 }).limit(500).select('id').lean();
  let seq = Math.max(ORDER_ID_BASE, ...last.map((o) => Number(o.id)).filter(Number.isFinite));

  const orders = [];
  const points = new Map<string, number>();
  for (let daysAgo = 45; daysAgo >= 1; daysAgo -= 1) {
    const count = 2 + Math.floor(Math.random() * 4);
    for (let n = 0; n < count; n += 1) {
      const placedAt = new Date(Date.now() - daysAgo * 864e5 - Math.floor(Math.random() * 10) * 36e5);
      const drink = pick(drinks);
      const extra = pick(extras);
      const lines = [
        { menuItemId: drink.id, name: drink.name, qty: 1 + Math.floor(Math.random() * 2), price: drink.price },
        { menuItemId: extra.id, name: extra.name, qty: 1, price: extra.price },
      ];
      const total = lines.reduce((a, l) => a + l.price * l.qty, 0);
      const customer = Math.random() < 0.8 ? pick(customers) : null;
      const cancelled = Math.random() < 0.05;
      seq += 1;
      orders.push({
        id: String(seq),
        branchId: customer?.branchId ?? customers[0].branchId,
        channel: pick(['app', 'kiosk', 'counter'] as const),
        customerId: customer?.id,
        customerName: customer?.name || 'Walk-in',
        customerPhone: customer?.phone || '',
        status: cancelled ? 'cancelled' : 'completed',
        lines,
        total,
        placedAt,
        readyAt: cancelled ? undefined : new Date(placedAt.getTime() + 5 * 6e4),
        completedAt: cancelled ? undefined : new Date(placedAt.getTime() + 10 * 6e4),
      });
      if (!cancelled && customer) points.set(customer.id, (points.get(customer.id) || 0) + pointsForTotal(total));
    }
  }
  await Order.insertMany(orders);
  // Through the points history, so balance and history keep adding up.
  const branchOf = new Map(customers.map((c) => [c.id, c.branchId]));
  for (const [id, p] of points) await movePoints(branchOf.get(id) as string, id, p, { reason: 'earn', actor: SYSTEM, note: 'Demo tickets' });
  console.log(`[demo] added ${orders.length} past tickets with food and pastries`);
}

async function main() {
  await connectDb();

  const existing = await MenuItem.find({ id: { $not: /^demo-/ } }).lean();
  if (!existing.length) {
    console.log('[demo] the menu is empty — run `npm run seed` first');
    await mongoose.disconnect();
    return;
  }

  let updated = 0;
  for (const item of existing) {
    const base = item.name.replace(/\s*\((S|M|L)\)$/, '');
    const d = EXISTING[base];
    if (!d) continue;
    const imageUrl = await photoFor(item.id, d.photo);
    await MenuItem.updateOne({ id: item.id }, { $set: { ...detailFields(d), imageUrl } });
    updated += 1;
  }
  console.log(`[demo] added detail and photos to ${updated} existing items`);

  for (const item of NEW_ITEMS) {
    const imageUrl = await photoFor(item.id, item.photo);
    await MenuItem.updateOne(
      { id: item.id },
      { $set: { name: item.name, category: item.category, price: item.price, ...detailFields(item), imageUrl, available: true, archived: false } },
      { upsert: true }
    );
  }
  console.log(`[demo] upserted ${NEW_ITEMS.length} new items (pastries, food, cold drinks)`);

  await addDemoOrders();

  const credits = Object.values(PHOTOS)
    .map(([, file, licence]) => `${file} — ${licence} — https://commons.wikimedia.org/wiki/File:${encodeURIComponent(file.replace(/ /g, '_'))}`)
    .join('\n');
  fs.writeFileSync(path.join(UPLOAD_DIR, `${DEMO_PHOTO_PREFIX}CREDITS.txt`), `Demo menu photos from Wikimedia Commons:\n${credits}\n`);

  await mongoose.disconnect();
}

main().catch((err) => {
  console.error('[demo] failed', err);
  process.exit(1);
});
