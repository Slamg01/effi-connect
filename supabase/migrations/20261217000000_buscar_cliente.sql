-- Buscador de clientes: localiza guías por cualquier dato del destinatario
-- (nombre, teléfono, documento, número de guía, dirección o ciudad).
-- Respeta lo que cada usuario puede ver: filtra por app_cuentas_visibles() y
-- la RLS de effi_guias ya limita las cuentas. security definer con search_path vacío.
create function public.buscar_cliente(p_texto text, p_limite int default 50)
returns table (
  cuenta text,
  guia text,
  nombre_destinatario text,
  telefonos_destinatario text,
  id_destinatario text,
  direccion_destinatario text,
  nombre_ciudad_destinatario text,
  nombre_provincia_destinatario text,
  nombre_transportadora text,
  estado text,
  fecha_trans timestamptz,
  valor_recaudo numeric,
  vigente boolean
)
language sql stable security definer set search_path = '' as $$
  with q as (select trim(coalesce(p_texto, '')) as t)
  select g.cuenta, g.guia, g.nombre_destinatario, g.telefonos_destinatario,
         g.id_destinatario, g.direccion_destinatario, g.nombre_ciudad_destinatario,
         g.nombre_provincia_destinatario, g.nombre_transportadora, g.estado,
         g.fecha_trans, g.valor_recaudo, g.vigente
  from public.effi_guias g, q
  where length(q.t) >= 3
    and g.cuenta = any (public.app_cuentas_visibles('guias'))
    and (
      g.guia ilike '%' || q.t || '%'
      or g.guia_adicional ilike '%' || q.t || '%'
      or g.nombre_destinatario ilike '%' || q.t || '%'
      or g.telefonos_destinatario ilike '%' || q.t || '%'
      or g.id_destinatario ilike '%' || q.t || '%'
      or g.direccion_destinatario ilike '%' || q.t || '%'
      or g.nombre_ciudad_destinatario ilike '%' || q.t || '%'
    )
  order by g.fecha_trans desc nulls last
  limit greatest(1, least(coalesce(p_limite, 50), 200));
$$;

-- Solo usuarios autenticados la ejecutan (la RLS de effi_guias filtra lo que ve cada uno).
revoke all on function public.buscar_cliente(text, int) from public, anon;
grant execute on function public.buscar_cliente(text, int) to authenticated, service_role;
