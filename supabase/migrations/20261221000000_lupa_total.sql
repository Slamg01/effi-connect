-- Lupa total: la búsqueda encuentra al cliente en cualquier estado (orden de venta, remisión o guía).
-- 1) Guarda teléfono, documento, dirección y número de pedido en las órdenes del Agente (auto_ordenes).
-- 2) auto_ingest los captura del dato crudo de Effi (mismos nombres que usa la función 'pedidos'; respaldo en la remisión).
-- 3) buscar_cliente une las guías (effi_guias) con las órdenes/remisiones que aún no tienen guía (auto_ordenes).

-- 1) Columnas nuevas en las órdenes del Agente.
alter table public.auto_ordenes add column if not exists telefono text;
alter table public.auto_ordenes add column if not exists documento text;
alter table public.auto_ordenes add column if not exists direccion text;
alter table public.auto_ordenes add column if not exists id_transaccion text;

-- 2) auto_ingest ahora captura teléfono, documento, dirección y número de transacción del pedido crudo
--    (o de la remisión como respaldo). El resto de la lógica queda igual.
create or replace function public.auto_ingest(p_cuenta text, p_ordenes jsonb, p_remisiones jsonb)
returns integer language plpgsql security definer set search_path = '' as $$
declare n integer;
begin
  with o as (
    select x from jsonb_array_elements(p_ordenes) r, jsonb_array_elements(r->'data') x
  ), rem as (
    select x from jsonb_array_elements(p_remisiones) r, jsonb_array_elements(r->'data') x
  ), filas as (
    select distinct on ((o.x->>'sucursal')::int, (o.x->>'id')::int)
      p_cuenta as cuenta, (o.x->>'sucursal')::int as sucursal, (o.x->>'id')::int as id,
      ((o.x->>'fecha_trans') || '+00')::timestamptz as fecha_orden,
      o.x->>'nombre_cliente' as cliente, o.x->>'nombre_ciudad' as ciudad, o.x->>'nombre_provincia' as provincia,
      (o.x->>'total')::numeric as total, o.x->>'nombre_ecommerce' as ecommerce, o.x->>'name_venta_ecommerce' as pedido,
      substring(o.x->>'observacion' from 'Dropshipping:\s*([A-Za-z0-9]+)') as convenio_orden,
      coalesce(ltrim(o.x->>'nombre_cliente') like '*%', false) as recuperado,
      o.x->>'estado' as est_orden, (o.x->>'vigente') = '1' as orden_vigente, o.x->>'responsable' as responsable_orden,
      (o.x->>'sucursal_remision_v')::int as sucursal_remision, (o.x->>'id_remision_v')::int as id_remision,
      ((rem.x->>'fecha_trans') || '+00')::timestamptz as rem_fecha,
      (rem.x->>'centro_costos')::int as rem_centro, rem.x->>'nombre_centro_costos' as rem_centro_nombre,
      rem.x->>'convenio_dropshipping' as rem_convenio, rem.x->>'nombre_convenio_dropshipping' as rem_convenio_nombre,
      case when rem.x is null then null else (rem.x->>'vigente') = '1' end as rem_vigente,
      rem.x->>'responsable' as rem_responsable,
      (rem.x->>'id_guia_transporte')::int as id_guia, rem.x->>'guia' as guia,
      rem.x->>'estado_dropshipping' as rem_dropshipping,
      o.x->>'id_transaccion' as id_transaccion,
      coalesce(o.x->>'celular_cliente', o.x->>'telefono_cliente', o.x->>'telefonos_cliente', o.x->>'celular', o.x->>'telefono',
               rem.x->>'celular_cliente', rem.x->>'telefono_cliente', rem.x->>'telefonos_cliente', rem.x->>'celular', rem.x->>'telefono') as telefono,
      coalesce(o.x->>'identificacion_cliente', o.x->>'documento_cliente', o.x->>'nit_cliente', o.x->>'documento',
               rem.x->>'identificacion_cliente', rem.x->>'documento_cliente') as documento,
      coalesce(o.x->>'direccion_cliente', o.x->>'direccion', rem.x->>'direccion_cliente', rem.x->>'direccion') as direccion
    from o
    left join rem on (rem.x->>'sucursal') = (o.x->>'sucursal_remision_v') and (rem.x->>'id') = (o.x->>'id_remision_v')
  )
  insert into public.auto_ordenes as a (cuenta, sucursal, id, fecha_orden, cliente, ciudad, provincia, total, ecommerce,
    pedido, convenio_orden, recuperado, est_orden, orden_vigente, responsable_orden, sucursal_remision, id_remision,
    rem_fecha, rem_centro, rem_centro_nombre, rem_convenio, rem_convenio_nombre, rem_vigente, rem_responsable, id_guia, guia,
    rem_dropshipping, id_transaccion, telefono, documento, direccion)
  select cuenta, sucursal, id, fecha_orden, cliente, ciudad, provincia, total, ecommerce, pedido, convenio_orden,
    recuperado, est_orden, orden_vigente, responsable_orden, sucursal_remision, id_remision, rem_fecha, rem_centro,
    rem_centro_nombre, rem_convenio, rem_convenio_nombre, rem_vigente, rem_responsable, id_guia, guia, rem_dropshipping,
    id_transaccion, telefono, documento, direccion
  from filas
  on conflict (cuenta, sucursal, id) do update set
    fecha_orden = excluded.fecha_orden, cliente = excluded.cliente, ciudad = excluded.ciudad,
    provincia = excluded.provincia, total = excluded.total, ecommerce = excluded.ecommerce, pedido = excluded.pedido,
    convenio_orden = excluded.convenio_orden, recuperado = excluded.recuperado, est_orden = excluded.est_orden,
    orden_vigente = excluded.orden_vigente, responsable_orden = excluded.responsable_orden,
    sucursal_remision = excluded.sucursal_remision, id_remision = excluded.id_remision,
    rem_fecha = coalesce(excluded.rem_fecha, a.rem_fecha), rem_centro = coalesce(excluded.rem_centro, a.rem_centro),
    rem_centro_nombre = coalesce(excluded.rem_centro_nombre, a.rem_centro_nombre),
    rem_convenio = coalesce(excluded.rem_convenio, a.rem_convenio),
    rem_convenio_nombre = coalesce(excluded.rem_convenio_nombre, a.rem_convenio_nombre),
    rem_vigente = coalesce(excluded.rem_vigente, a.rem_vigente),
    rem_responsable = coalesce(excluded.rem_responsable, a.rem_responsable),
    id_guia = coalesce(excluded.id_guia, a.id_guia), guia = coalesce(excluded.guia, a.guia),
    rem_dropshipping = coalesce(excluded.rem_dropshipping, a.rem_dropshipping),
    id_transaccion = coalesce(excluded.id_transaccion, a.id_transaccion),
    telefono = coalesce(excluded.telefono, a.telefono),
    documento = coalesce(excluded.documento, a.documento),
    direccion = coalesce(excluded.direccion, a.direccion),
    actualizado_en = now()
  where (a.fecha_orden, a.cliente, a.total, a.convenio_orden, a.est_orden, a.orden_vigente, a.id_remision,
         a.rem_centro, a.rem_convenio, a.rem_vigente, a.id_guia, a.guia, a.rem_dropshipping,
         a.telefono, a.documento, a.direccion, a.id_transaccion)
    is distinct from
        (excluded.fecha_orden, excluded.cliente, excluded.total, excluded.convenio_orden, excluded.est_orden,
         excluded.orden_vigente, excluded.id_remision, coalesce(excluded.rem_centro, a.rem_centro),
         coalesce(excluded.rem_convenio, a.rem_convenio), coalesce(excluded.rem_vigente, a.rem_vigente),
         coalesce(excluded.id_guia, a.id_guia), coalesce(excluded.guia, a.guia),
         coalesce(excluded.rem_dropshipping, a.rem_dropshipping),
         coalesce(excluded.telefono, a.telefono), coalesce(excluded.documento, a.documento),
         coalesce(excluded.direccion, a.direccion), coalesce(excluded.id_transaccion, a.id_transaccion));
  get diagnostics n = row_count;
  update public.auto_config set ultima_corrida = now(), ultimo_error = null where cuenta = p_cuenta;
  return n;
end $$;

-- 3) Lupa total: une guías + órdenes/remisiones sin guía. Devuelve el tipo y el estado de cada resultado.
drop function if exists public.buscar_cliente(text, int);
create function public.buscar_cliente(p_texto text, p_limite int default 50)
returns table (
  tipo text, estado text, cuenta text, nombre text, telefono text, documento text,
  guia text, pedido text, ciudad text, provincia text, transportadora text,
  fecha timestamptz, valor numeric, vigente boolean
)
language sql stable security definer set search_path = '' as $$
  with q as (select trim(coalesce(p_texto, '')) as t),
       lim as (select greatest(1, least(coalesce(p_limite, 50), 200)) as k)
  select u.tipo, u.estado, u.cuenta, u.nombre, u.telefono, u.documento, u.guia, u.pedido,
         u.ciudad, u.provincia, u.transportadora, u.fecha, u.valor, u.vigente
  from (
    -- Guías (envíos ya creados).
    select 'Guía'::text as tipo, g.estado, g.cuenta, g.nombre_destinatario as nombre,
      g.telefonos_destinatario as telefono, g.id_destinatario as documento, g.guia,
      null::text as pedido, g.nombre_ciudad_destinatario as ciudad, g.nombre_provincia_destinatario as provincia,
      g.nombre_transportadora as transportadora, g.fecha_trans as fecha, g.valor_recaudo as valor, g.vigente
    from public.effi_guias g, q
    where length(q.t) >= 3
      and g.cuenta = any (public.app_cuentas_visibles('guias'))
      and (g.guia ilike '%' || q.t || '%' or g.guia_adicional ilike '%' || q.t || '%'
        or g.nombre_destinatario ilike '%' || q.t || '%' or g.telefonos_destinatario ilike '%' || q.t || '%'
        or g.id_destinatario ilike '%' || q.t || '%' or g.direccion_destinatario ilike '%' || q.t || '%'
        or g.nombre_ciudad_destinatario ilike '%' || q.t || '%')
    union all
    -- Órdenes de venta y remisiones que aún no tienen guía (lo que la lupa no veía antes).
    select case when a.id_remision is not null then 'Remisión' else 'Orden de venta' end as tipo,
      coalesce(a.est_orden, case when a.orden_vigente is not true then 'Anulada' end) as estado,
      a.cuenta, a.cliente as nombre, a.telefono, a.documento, a.guia,
      coalesce(a.id_transaccion, a.pedido, a.id::text) as pedido,
      a.ciudad, a.provincia, null::text as transportadora,
      a.fecha_orden as fecha, a.total as valor, a.orden_vigente as vigente
    from public.auto_ordenes a, q
    where length(q.t) >= 3
      and a.guia is null
      and a.cuenta = any (public.app_cuentas_visibles('guias'))
      and (a.cliente ilike '%' || q.t || '%' or a.telefono ilike '%' || q.t || '%'
        or a.documento ilike '%' || q.t || '%' or a.direccion ilike '%' || q.t || '%'
        or a.ciudad ilike '%' || q.t || '%' or a.pedido ilike '%' || q.t || '%'
        or a.id_transaccion ilike '%' || q.t || '%' or a.id::text = q.t)
  ) u
  order by u.fecha desc nulls last
  limit (select k from lim);
$$;

revoke all on function public.buscar_cliente(text, int) from public, anon;
grant execute on function public.buscar_cliente(text, int) to authenticated, service_role;
