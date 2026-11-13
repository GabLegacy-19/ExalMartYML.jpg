# Imagen oficial de Odoo 17 + nuestra configuracion
FROM odoo:17.0
USER root
COPY odoo.conf /etc/odoo/odoo.conf
RUN chown odoo:odoo /etc/odoo/odoo.conf
USER odoo
EXPOSE 8069
