extends RefCounted

# Workshop, raw materials, duration, price, sign colour, optional fuel cost.
const GOODS := {
	"un": ["Değirmen", {"crop_corn":2}, 60, 135, Color("db6948"), 0],
	"ekmek": ["Fırın", {"un":1,"prod_egg":1}, 90, 215, Color("da9038"), 0],
	"peynir": ["Mandıra", {"prod_milk":2}, 120, 245, Color("529ac4"), 0],
	"nal": ["Metal Atölyesi", {}, 150, 105, Color("695995"), 55],
	"meyve_suyu": ["Meyve Tezgâhı", {"crop_strawberry":2}, 75, 235, Color("cf5285"), 0],
	"kumas": ["Dokuma Atölyesi", {"prod_wool":2}, 110, 155, Color("27978d"), 0],
}
const PRODUCE := {
	"apple":[18,Color("ee4236")],"orange":[24,Color("ff8e1d")],"lemon":[32,Color("ffdd16")],
	"honey":[75,Color("efad24")],"honey_apple":[135,Color("c95c25")],"lemonade":[99,Color("f6cc4c")]}
const NAMES := {"apple":"Elma","orange":"Portakal","lemon":"Limon","honey":"Bal","honey_apple":"Ballı elma","lemonade":"Portakallı limonata","un":"Mısır unu","ekmek":"Ekmek","peynir":"Peynir","nal":"At nalı","meyve_suyu":"Çilek suyu","kumas":"Kumaş"}
const PRIZES := [["coin",30],["seed_carrot",4],["gem",2],["coin",55],["seed_tomato",3],["gem",1],["coin",80],["gem",4]]
const BADGES := {
	"quests":["Ana görev tamamla",10,3],
	"harvest":["Ürün hasat et",30,2],
	"orders":["Sipariş teslim et",5,3],
	"craft":["Atölyeden ürün al",6,4],
	"chests":["Gizli sandık aç",3,3],
	"fish_catch":["Balık tut",10,3],
	"spin":["Çarkı çevir",3,2],
	"travel":["Adalar arası yolculuk yap",3,2],
}
