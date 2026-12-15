package fi.alavesa.nuke;

import net.kyori.adventure.key.Key;
import net.kyori.adventure.resource.ResourcePackInfo;
import net.kyori.adventure.resource.ResourcePackRequest;
import net.kyori.adventure.text.Component;
import org.bukkit.Bukkit;
import org.bukkit.event.EventHandler;
import org.bukkit.event.Listener;
import org.bukkit.event.player.PlayerJoinEvent;
import org.bukkit.plugin.java.JavaPlugin;

import java.net.URI;
import java.util.UUID;
import java.util.regex.Pattern;

/** Cinematic explosion: spawns one shader-driven ItemDisplay per /nuke. Paper 26.3 only, resource pack mandatory. */
public final class NukePlugin extends JavaPlugin implements Listener {
    private static final Pattern SHA1 = Pattern.compile("[0-9a-fA-F]{40}");

    private ResourcePackRequest packRequest;
    private ExplosionService explosions;

    @Override
    public void onEnable() {
        saveDefaultConfig();
        String mc = Bukkit.getMinecraftVersion();
        if (!mc.equals("26.3")) {
            fail("Nuke supports Minecraft/Paper 26.3 only, this server is " + mc + ". There is no fallback.");
            return;
        }
        String url = getConfig().getString("resource-pack.url", "").trim();
        String sha1 = getConfig().getString("resource-pack.sha1", "").trim();
        if (url.isEmpty() || sha1.isEmpty()) {
            fail("resource-pack.url and resource-pack.sha1 must both be set in config.yml (the pack is mandatory). "
                    + "Run tools/build_pack.sh, host dist/nuke-pack.zip and paste the URL and SHA-1.");
            return;
        }
        if (!SHA1.matcher(sha1).matches()) {
            fail("resource-pack.sha1 must be 40 hex characters, got: '" + sha1 + "'");
            return;
        }
        URI uri;
        try {
            uri = URI.create(url);
            if (uri.getScheme() == null || !(uri.getScheme().equals("http") || uri.getScheme().equals("https"))) {
                throw new IllegalArgumentException("scheme must be http or https");
            }
        } catch (IllegalArgumentException e) {
            fail("resource-pack.url is not a valid http(s) URL: " + e.getMessage());
            return;
        }
        // stable id derived from the hash: clients re-download only when the pack actually changed
        UUID packId = UUID.nameUUIDFromBytes(("nuke:" + sha1.toLowerCase()).getBytes());
        packRequest = ResourcePackRequest.resourcePackRequest()
                .packs(ResourcePackInfo.resourcePackInfo(packId, uri, sha1.toLowerCase()))
                .required(true)
                .replace(false)
                .prompt(Component.text(getConfig().getString("resource-pack.prompt", "The explosion effect needs this resource pack.")))
                .build();

        explosions = new ExplosionService(this);
        getServer().getPluginManager().registerEvents(this, this);
        NukeCommand command = new NukeCommand(this, explosions);
        var cmd = getCommand("nuke");
        cmd.setExecutor(command);
        cmd.setTabCompleter(command);
        getLogger().info("Nuke " + getPluginMeta().getVersion() + " enabled for Minecraft " + mc + ", pack " + url);
    }

    @Override
    public void onDisable() {
        if (explosions != null) {
            explosions.shutdown();
        }
    }

    @EventHandler
    public void onJoin(PlayerJoinEvent event) {
        event.getPlayer().sendResourcePacks(packRequest);
    }

    static Key key(String path) {
        return Key.key("nuke", path);
    }

    private void fail(String message) {
        getLogger().severe("REFUSING TO ENABLE: " + message);
        getServer().getPluginManager().disablePlugin(this);
    }
}
