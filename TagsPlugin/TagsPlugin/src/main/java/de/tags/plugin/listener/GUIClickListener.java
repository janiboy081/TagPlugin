package de.tags.plugin.listener;
import de.tags.plugin.TagsPlugin;
import de.tags.plugin.gui.*;
import de.tags.plugin.manager.*;
import de.tags.plugin.model.*;
import de.tags.plugin.util.ColorUtil;
import org.bukkit.Material;
import org.bukkit.entity.Player;
import org.bukkit.event.*;
import org.bukkit.event.inventory.InventoryClickEvent;
import org.bukkit.inventory.ItemStack;
import java.util.*;
public class GUIClickListener implements Listener {
    private final TagsPlugin plugin;
    private final MainMenuGUI mainMenu;
    private final TagSelectGUI tagSelect;
    private final TeamTagGUI teamTagGUI;
    private final AdminGUI adminGUI;
    public GUIClickListener(TagsPlugin plugin) {
        this.plugin = plugin;
        this.mainMenu   = new MainMenuGUI(plugin);
        this.tagSelect  = new TagSelectGUI(plugin);
        this.teamTagGUI = new TeamTagGUI(plugin);
        this.adminGUI   = new AdminGUI(plugin);
    }
    @EventHandler
    public void onClick(InventoryClickEvent e) {
        if (!(e.getWhoClicked() instanceof Player player)) return;
        String title = e.getView().getTitle();
        ItemStack item = e.getCurrentItem();
        if (item == null || item.getType() == Material.AIR) return;
        if (GUIHelper.isGlass(item)) { e.setCancelled(true); return; }
        TagManager tm     = plugin.getTagManager();
        TeamTagManager ttm = plugin.getTeamTagManager();
        String mainT  = ColorUtil.colorize(plugin.getConfig().getString("gui.main-title",  ""));
        String tagsT  = ColorUtil.colorize(plugin.getConfig().getString("gui.tags-title",  ""));
        String teamT  = ColorUtil.colorize(plugin.getConfig().getString("gui.team-title",  ""));
        String adminT = ColorUtil.colorize(plugin.getConfig().getString("gui.admin-title", ""));
        String colorT = ColorUtil.colorize(plugin.getConfig().getString("gui.color-title", ""));
        String iName  = item.getItemMeta() != null ? item.getItemMeta().getDisplayName() : "";
        // ── Hauptmenue ────────────────────────────────────────────────────────
        if (title.equals(mainT)) {
            e.setCancelled(true);
            if (iName.equals(ColorUtil.colorize("&6>> Tag auswaehlen <<")))                             tagSelect.open(player);
            else if (iName.equals(ColorUtil.colorize("&d>> Eigener Team-Tag <<")))                      teamTagGUI.open(player);
            else if (iName.equals(ColorUtil.colorize("&c>> Admin-Panel <<")) && player.hasPermission("tags.admin")) adminGUI.open(player);
        }
        // ── Tag-Auswahl ───────────────────────────────────────────────────────
        else if (title.equals(tagsT)) {
            e.setCancelled(true);
            if (iName.equals(ColorUtil.colorize("&7<< Zurueck")))   { mainMenu.open(player); return; }
            if (item.getType() == Material.BARRIER) { tm.removeTag(player); player.sendMessage(tm.formatMsg("tag-removed")); tagSelect.open(player); return; }
            for (Tag tag : tm.getAllTags()) {
                if (ColorUtil.colorize(tag.getDisplayName()).equals(iName)) {
                    if (!player.hasPermission(tag.getPermission())) { player.sendMessage(tm.formatMsg("no-permission")); return; }
                    tm.setTag(player, tag.getId());
                    player.sendMessage(tm.formatMsg("tag-selected", Map.of("tag", ColorUtil.colorize(tag.getName()))));
                    tagSelect.open(player); return;
                }
            }
        }
        // ── Team-Tag Menue ────────────────────────────────────────────────────
        else if (title.equals(teamT)) {
            e.setCancelled(true);
            if (iName.equals(ColorUtil.colorize("&7<< Zurueck")))          { mainMenu.open(player); return; }
            if (iName.equals(ColorUtil.colorize("&aTeam-Tag erstellen"))) {
                if (ttm.hasTeamTag(player.getUniqueId())) { player.sendMessage(tm.formatMsg("team-exists")); return; }
                player.closeInventory();
                plugin.getChatInputManager().expectInput(player.getUniqueId(), "team_name");
                player.sendMessage(tm.formatMsg("team-name-prompt")); return;
            }
            if (iName.equals(ColorUtil.colorize("&bFarbe aendern")))       { teamTagGUI.openColorPicker(player); return; }
            if (iName.equals(ColorUtil.colorize("&eAls Tag aktivieren"))) {
                tm.setTag(player, "team_" + player.getUniqueId());
                player.sendMessage(tm.formatMsg("tag-selected", Map.of("tag", ttm.getTeamTag(player.getUniqueId()).getFormatted())));
                teamTagGUI.open(player); return;
            }
            if (iName.equals(ColorUtil.colorize("&cTag loeschen"))) {
                ttm.deleteTeamTag(player.getUniqueId());
                if (("team_" + player.getUniqueId()).equals(tm.getTagId(player))) tm.removeTag(player);
                player.sendMessage(tm.formatMsg("team-deleted")); teamTagGUI.open(player); return;
            }
        }
        // ── Farbauswahl ───────────────────────────────────────────────────────
        else if (title.equals(colorT)) {
            e.setCancelled(true);
            if (iName.equals(ColorUtil.colorize("&7<< Zurueck"))) { teamTagGUI.open(player); return; }
            for (Map.Entry<String, de.tags.plugin.util.ColorUtil.ColorEntry> entry : de.tags.plugin.util.ColorUtil.COLORS.entrySet()) {
                if (ColorUtil.colorize(entry.getValue().displayName()).equals(iName)) {
                    TeamTag tt = ttm.getTeamTag(player.getUniqueId());
                    if (tt != null) {
                        tt.setColorCode(entry.getKey()); ttm.save();
                        player.sendMessage(tm.formatMsg("tag-selected", Map.of("tag", tt.getFormatted())));
                    }
                    teamTagGUI.open(player); return;
                }
            }
        }
        // ── Admin Panel ───────────────────────────────────────────────────────
        else if (title.equals(adminT)) {
            e.setCancelled(true);
            if (iName.equals(ColorUtil.colorize("&7<< Zurueck")))         { mainMenu.open(player); return; }
            if (iName.equals(ColorUtil.colorize("&aConfig neu laden")))   { plugin.reloadConfig(); player.sendMessage(ColorUtil.colorize("&aConfig neu geladen!")); adminGUI.open(player); return; }
            if (e.isRightClick() && item.getType() == Material.NAME_TAG) {
                var meta = item.getItemMeta();
                if (meta != null && meta.getLore() != null) {
                    for (String line : meta.getLore()) {
                        String stripped = line.replaceAll("\u00a7[0-9a-fklmnorA-FKLMNOR]", "");
                        if (stripped.startsWith("Besitzer:")) {
                            String ownerName = stripped.replace("Besitzer:", "").trim();
                            for (UUID uuid : ttm.getAll().keySet()) {
                                var op = plugin.getServer().getOfflinePlayer(uuid);
                                if (ownerName.equals(op.getName())) {
                                    ttm.deleteTeamTag(uuid);
                                    player.sendMessage(ColorUtil.colorize("&cTeam-Tag von &f" + ownerName + " &cgeloescht!"));
                                    adminGUI.open(player); return;
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
