-- KapraSilai: 10 - new stitching prices (1 Jan 2027). Must match PRICE_FROM in darzi/config.js.
-- Only new orders use these prices. Old orders and all other prices stay as they are.
update public.kapra_settings
   set value = value || '{"Shalwar Kameez":1800,"Ladies Suit":2500,"Bachon ka Suit":1200}'::jsonb
 where key = 'prices'
returning value;
