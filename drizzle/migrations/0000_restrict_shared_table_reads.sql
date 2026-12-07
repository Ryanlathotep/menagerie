DROP POLICY IF EXISTS "Anyone can read game data" ON public.game_data_overrides;
DROP POLICY IF EXISTS "Anyone can read sprites" ON public.custom_sprites;
DROP POLICY IF EXISTS "Discoveries are world-readable" ON public.crafting_recipes_discovered;
DROP POLICY IF EXISTS "arena_champions read all" ON public.arena_champions;

CREATE POLICY "Admins can read game data"
ON public.game_data_overrides
FOR SELECT
TO authenticated
USING (public.has_role(auth.uid(), 'admin'::public.app_role));

CREATE POLICY "Admins can read sprites"
ON public.custom_sprites
FOR SELECT
TO authenticated
USING (public.has_role(auth.uid(), 'admin'::public.app_role));

CREATE POLICY "arena_champions read own"
ON public.arena_champions
FOR SELECT
TO authenticated
USING (auth.uid() = user_id);

REVOKE SELECT ON public.game_data_overrides FROM anon;
REVOKE SELECT ON public.custom_sprites FROM anon;
REVOKE SELECT ON public.crafting_recipes_discovered FROM anon, authenticated;
REVOKE SELECT ON public.arena_champions FROM anon;

CREATE OR REPLACE FUNCTION public.get_public_game_data_overrides(_data_types text[] DEFAULT NULL)
RETURNS TABLE(data_type text, data_key text, data_value jsonb, updated_at timestamp with time zone)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
  SELECT g.data_type, g.data_key, g.data_value, g.updated_at
  FROM public.game_data_overrides g
  WHERE _data_types IS NULL OR g.data_type = ANY(_data_types)
  ORDER BY g.updated_at DESC;
$function$;

CREATE OR REPLACE FUNCTION public.get_public_crafting_recipes(_hash text DEFAULT NULL, _limit integer DEFAULT 500)
RETURNS TABLE(
  hash text,
  blueprint_id text,
  item_name text,
  grid_json jsonb,
  grid_size integer,
  discovered_by_username text,
  discovered_at timestamp with time zone,
  world_seed text,
  inventor_station_kind text,
  inventor_station_tier integer,
  inventor_station_stats jsonb
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
  SELECT
    c.hash,
    c.blueprint_id,
    c.item_name,
    c.grid_json,
    c.grid_size,
    c.discovered_by_username,
    c.discovered_at,
    c.world_seed,
    c.inventor_station_kind,
    c.inventor_station_tier,
    c.inventor_station_stats
  FROM public.crafting_recipes_discovered c
  WHERE _hash IS NULL OR c.hash = _hash
  ORDER BY c.discovered_at DESC
  LIMIT GREATEST(1, LEAST(COALESCE(_limit, 500), 500));
$function$;

CREATE OR REPLACE FUNCTION public.get_public_arena_champions(_cadence text, _limit integer DEFAULT 10)
RETURNS TABLE(
  username text,
  cadence text,
  team_name text,
  wins integer,
  world_seed bigint,
  achieved_at timestamp with time zone
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
  SELECT a.username, a.cadence, a.team_name, a.wins, a.world_seed, a.achieved_at
  FROM public.arena_champions a
  WHERE a.cadence = _cadence
  ORDER BY a.wins DESC, a.achieved_at DESC
  LIMIT GREATEST(1, LEAST(COALESCE(_limit, 10), 100));
$function$;

REVOKE EXECUTE ON FUNCTION public.get_public_game_data_overrides(text[]) FROM public;
REVOKE EXECUTE ON FUNCTION public.get_public_crafting_recipes(text, integer) FROM public;
REVOKE EXECUTE ON FUNCTION public.get_public_arena_champions(text, integer) FROM public;

GRANT EXECUTE ON FUNCTION public.get_public_game_data_overrides(text[]) TO anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.get_public_crafting_recipes(text, integer) TO anon, authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.get_public_arena_champions(text, integer) TO anon, authenticated, service_role;