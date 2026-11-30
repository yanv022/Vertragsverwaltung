--------------------------------------------------------------------------------
-- 05_stammdaten.sql
-- Produkte (Tarife). Vereinfachtes Tarifmodell, keine echte Aktuarik.
--------------------------------------------------------------------------------
insert into produkt (produkt_code, bezeichnung, grundsatz_promille, aktiv)
values ('RLV',   'Risikolebensversicherung',               1.800, 'J');

insert into produkt (produkt_code, bezeichnung, grundsatz_promille, aktiv)
values ('KLV',   'Kapitallebensversicherung',             32.000, 'J');

insert into produkt (produkt_code, bezeichnung, grundsatz_promille, aktiv)
values ('RENTE', 'Private Rentenversicherung',            28.000, 'J');

insert into produkt (produkt_code, bezeichnung, grundsatz_promille, aktiv)
values ('FONDS', 'Fondsgebundene Lebensversicherung',     30.000, 'J');

-- Alttarif: nur noch im Bestand, kein Neugeschäft
insert into produkt (produkt_code, bezeichnung, grundsatz_promille, aktiv)
values ('KLV98', 'Kapitallebensversicherung Tarif 1998',  38.000, 'N');

commit;
